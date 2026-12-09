const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { before, test } = require('node:test');
const { createContext, runInContext } = require('node:vm');

const source = process.env.LAUNCHER_SOURCE || join(__dirname, '..', 'configs', 'quickshell', 'win11-start-menu');
const logic = createContext({});

before(() => {
    const file = join(source, 'LauncherLogic.js');
    let script;
    try {
        script = readFileSync(file, 'utf8');
    } catch (error) {
        if (error.code === 'ENOENT') assert.fail('The QML catalog and state module does not exist yet');
        throw error;
    }
    runInContext(script, logic, { filename: file });
});

function app(id, name, fields = {}) {
    return { id, name, genericName: '', keywords: [], categories: [], noDisplay: false, ...fields };
}

function ids(rows) {
    return Array.from(rows, row => row.id);
}

function state(text, defaults = ['default']) {
    const { pinned, recent } = logic.decodeState(text, defaults);
    return { pinned: Array.from(pinned), recent: Array.from(recent) };
}

test('the catalog excludes hidden applications and breaks equal names by ID', () => {
    const rows = logic.indexApplications([
        app('b-beta', 'Beta'), app('hidden', 'Aardvark', { noDisplay: true }),
        app('a-beta', 'Beta'), app('alpha', 'Alpha'),
    ]);
    assert.deepEqual(ids(rows), ['alpha', 'a-beta', 'b-beta']);
    assert.deepEqual(ids(logic.search(rows, 'beta')), ['a-beta', 'b-beta']);
});

test('exact name, word prefix and contained name outrank matching metadata', () => {
    const rows = logic.indexApplications([
        app('keywords', 'Aardvark', { keywords: ['Firefox'] }), app('fox', 'Firefox'),
        app('developer', 'Browser Firefox Developer'), app('other', 'UltraFirefox'),
    ]);
    assert.deepEqual(ids(logic.search(rows, '  FiReFoX ')), ['fox', 'developer', 'other', 'keywords']);
});

test('search collapses redundant whitespace without discarding accented letters', () => {
    const rows = logic.indexApplications([app('editor', 'Éditeur de texte')]);
    assert.deepEqual(ids(logic.search(rows, '  ÉDITEUR  de ')), ['editor']);
    assert.deepEqual(ids(logic.search(rows, 'editeur')), []);
});

test('a search uses desktop ID, generic name and categories as secondary fields', () => {
    const rows = logic.indexApplications([app('org.example.Audio', 'Recorder', {
        genericName: 'Voice notes', categories: ['Multimedia'],
    })]);
    for (const term of ['example.audio', 'voice notes', 'multimedia']) {
        assert.deepEqual(ids(logic.search(rows, term)), ['org.example.Audio']);
    }
});

test('search corrects either wrong layout only after literal matches', () => {
    const rows = logic.indexApplications([
        app('fox', 'Firefox'), app('notes', 'Заметки'),
        app('literal', 'Команды', { keywords: ['ашкуащч'] }),
    ]);
    assert.deepEqual(ids(logic.search(rows, 'ашкуащч')), ['literal', 'fox']);
    assert.deepEqual(ids(logic.search(rows, 'pfvtnrb')), ['notes']);
    assert.deepEqual(ids(logic.search(rows, 'fшrefox')), []);
});

test('blank input and unmatched input never select an application', () => {
    const rows = logic.indexApplications([app('fox', 'Firefox')]);
    assert.deepEqual(ids(logic.search(rows, ' \t ')), []);
    assert.deepEqual(ids(logic.search(rows, 'not installed')), []);
});

test('version-2 state preserves app order and missing IDs', () => {
    assert.deepEqual(state('{"version":2,"pinned":["firefox","missing","nemo"],"recent":["nemo"]}'), {
        pinned: ['firefox', 'missing', 'nemo'], recent: ['nemo'],
    });
    assert.deepEqual(state('{"version":2,"pinned":[]}'), { pinned: [], recent: [] });
});

test('missing, corrupted and unknown-version state use defaults', () => {
    for (const content of ['', '{', '{"version":1,"pinned":["old"]}', '{"version":2,"pinned":null}']) {
        assert.deepEqual(state(content), { pinned: ['default'], recent: [] });
    }
});

test('reordering visible pins neither moves nor deletes unavailable pins', () => {
    const original = ['a', 'offline', 'b', 'c'];
    assert.deepEqual(Array.from(logic.reorderPins(original, ['a', 'b', 'c'], 'a', 2)), ['b', 'offline', 'c', 'a']);
    assert.deepEqual(original, ['a', 'offline', 'b', 'c']);
    assert.deepEqual(Array.from(logic.reorderPins(original, ['a', 'b', 'c'], 'b', 1)), original);
    assert.deepEqual(Array.from(logic.reorderPins(original, ['a', 'b', 'c'], 'b', -1)), original);
});

test('recent launches keep the latest app first and at most eight distinct IDs', () => {
    const original = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
    assert.deepEqual(Array.from(logic.recordRecent(original, 'x')), ['x', 'a', 'b', 'c', 'd', 'e', 'f', 'g']);
    assert.deepEqual(Array.from(logic.recordRecent(original, 'c')), ['c', 'a', 'b', 'd', 'e', 'f', 'g', 'h']);
});

test('launches run in their own app scope with an escaped desktop ID', () => {
    const command = Array.from(logic.scopedCommand('discord-canary', ['DiscordCanary', '--flag'], 'ab12'));
    assert.deepEqual(command, [
        'systemd-run', '--user', '--scope', '--quiet', '--collect', '--slice=app-graphical.slice',
        '--unit=app-discord\\x2dcanary-ab12.scope', '--', 'DiscordCanary', '--flag',
    ]);
    assert.equal(logic.escapeUnitPart('org.gnome.Nautilus'), 'org.gnome.Nautilus');
    assert.equal(logic.escapeUnitPart('.hidden app'), '\\x2ehidden\\x20app');
});
