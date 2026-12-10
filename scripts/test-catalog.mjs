import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const source = readFileSync(new URL("../Sources/UYTMusic/MusicCatalog.swift", import.meta.url), "utf8");
const [revision, read] = [...source.matchAll(/static let (?:revision|read) = #"""\s*([\s\S]*?)\s*"""#/g)]
    .map((match) => match[1]);
const location = { href: "https://music.youtube.com/", origin: "https://music.youtube.com", pathname: "/" };
const shape = {
    getClientRects: () => [1],
    closest: () => null,
    querySelector: () => null,
    querySelectorAll: () => [],
    parentElement: null,
    getAttribute: () => null
};
const heading = (title) => ({
    ...shape, tagName: "H2", innerText: title, matches: () => true,
    nodeType: 1
});
const link = (href, title) => ({
    ...shape, href, innerText: title, matches: () => false
});
const nodes = [
    heading("Listen again"),
    link("https://[broken", "Bad card"),
    link("https://other.invalid/watch?v=abcdefghijk", "External"),
    link("https://music.youtube.com/watch?v=abcdefghijk", "Real song"),
    heading("New releases"),
    link("https://music.youtube.com/playlist?list=OLAK5uy_example", "Real album"),
    link("https://music.youtube.com/browse/VLOLAK5uy_example", "Album alias"),
    link("https://music.youtube.com/playlist?list=PL_example", "Real playlist"),
    heading("Recommended artists"),
    link("https://music.youtube.com/channel/UC_example", "Real artist")
];
const document = {
    querySelectorAll(selector) { return selector.includes("a[href]") ? nodes : []; }
};
const getComputedStyle = () => ({ visibility: "visible" });
const parsed = JSON.parse(new Function("document", "location", "getComputedStyle", read)(document, location, getComputedStyle));
assert.deepEqual(parsed.sections.map((section) => section.title), ["Listen again", "New releases", "Recommended artists"]);
assert.deepEqual(parsed.sections.map((section) => section.items.map((item) => item.kind)), [["song"], ["album", "playlist"], ["artist"]]);
assert.equal(parsed.sections[0].items[0].artwork, "https://i.ytimg.com/vi/abcdefghijk/mqdefault.jpg");

let receiveMutations;
class Observer {
    constructor(callback) { receiveMutations = callback; }
    observe() {}
}
const revisionState = {};
const observe = new Function("document", "globalThis", "Node", "MutationObserver", revision);
const getRevision = () => observe(document, revisionState, { ELEMENT_NODE: 1 }, Observer);
assert.equal(getRevision(), 0);
const playbackNode = { nodeType: 1, closest: () => true };
receiveMutations([{ type: "childList", target: playbackNode }]);
assert.equal(getRevision(), 0);
receiveMutations([{ type: "childList", target: heading("New recommendations"), addedNodes: [], removedNodes: [] }]);
assert.equal(getRevision(), 1);
console.log("Live catalog extraction and change tracking checks passed.");
