enum InStreamAdFilter {
    static let script = #"""
    (() => {
        if (location.origin !== "https://music.youtube.com") return;

        const adState = ".ad-showing, .ad-interrupting";
        const skipButtons = ".ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern";
        let mutedByFilter = null;
        let accelerated = null;
        let clickedButton = null;

        function restoreAudio() {
            if (mutedByFilter) mutedByFilter.muted = false;
            mutedByFilter = null;
        }

        function restoreRate() {
            if (accelerated && accelerated.media.playbackRate === accelerated.appliedRate) {
                accelerated.media.playbackRate = accelerated.previousRate;
            }
            accelerated = null;
        }

        function processPlayer() {
            const player = document.querySelector("ytmusic-player #movie_player, #movie_player");
            const ad = player?.matches(adState);
            const media = ad ? player.querySelector("video.html5-main-video, video, audio") : null;
            if (mutedByFilter !== media) restoreAudio();
            if (accelerated?.media !== media) restoreRate();

            if (!ad) {
                clickedButton = null;
                return;
            }

            if (media && !media.muted) {
                media.muted = true;
                mutedByFilter = media;
            }

            const container = player.closest("ytmusic-player") ?? player;
            const skip = [...container.querySelectorAll(skipButtons + ", button, [role=button]")].find(button => {
                const label = (button.getAttribute("aria-label") || button.textContent || "").trim();
                const isSkip = button.matches(skipButtons) || /^(skip|skip ads?)$/i.test(label);
                return isSkip && !button.disabled && button.getAttribute("aria-disabled") !== "true" &&
                    button.getClientRects().length > 0 && getComputedStyle(button).visibility === "visible";
            });
            if (skip && skip !== clickedButton) {
                clickedButton = skip;
                skip.click();
                return;
            }

            // Let the ad reach its normal end so the player advances to the song.
            if (media && !media.paused && !accelerated) {
                const previousRate = media.playbackRate;
                try { media.playbackRate = 4; }
                catch { /* This media pipeline may restrict playback speed. */ }
                accelerated = { media, previousRate, appliedRate: media.playbackRate };
            }
        }

        // Media events cover playback starts and progress. Class changes also cover ad exit
        // when YouTube reuses the same media element for the next song.
        let scheduled = false;
        let stopped = false;
        function schedule() {
            if (scheduled || stopped) return;
            scheduled = true;
            queueMicrotask(() => {
                scheduled = false;
                if (!stopped) processPlayer();
            });
        }

        const events = ["playing", "timeupdate", "durationchange", "loadedmetadata", "volumechange"];
        for (const event of events) document.addEventListener(event, schedule, true);
        const observer = new MutationObserver(records => {
            if (records.some(record => record.target.id === "movie_player") ||
                document.querySelector("#movie_player.ad-showing, #movie_player.ad-interrupting")) schedule();
        });
        observer.observe(document, { subtree: true, childList: true, attributes: true, attributeFilter: ["class"] });

        globalThis.stopUYTAdFilter = () => {
            stopped = true;
            observer.disconnect();
            for (const event of events) document.removeEventListener(event, schedule, true);
            restoreAudio();
            restoreRate();
        };
        schedule();
    })();
    """#
}
