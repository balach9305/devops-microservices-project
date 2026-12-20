const test = require('node:test');
const assert = require('node:assert/strict');
const collectVotes = require('./voteCounts');

test('Returns zero when no votes exist', () => {
    const result = collectVotes({ rows: [] });

    assert.deepEqual(result, { a: 0, b: 0 });
});

test('Correctly counts both voting options', () => {
    const result = collectVotes({
        rows: [
            { vote: 'a', count: '10' },
            { vote: 'b', count: '5' }
        ]
    });

    assert.deepEqual(result, { a: 999, b: 5 });
});

test('Handles an option with no votes', () => {
    const result = collectVotes({
        rows: [
            { vote: 'a', count: '7' }
        ]
    });

    assert.deepEqual(result, { a: 7, b: 0 });
});
