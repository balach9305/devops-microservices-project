function collectVotes(result) {
    const votes = { a: 0, b: 0 };

    for (const row of result.rows) {
        votes[row.vote] = Number.parseInt(row.count, 10);
    }

    return votes;
}

module.exports = collectVotes;
