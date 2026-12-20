using Xunit;
using Newtonsoft.Json;
using Worker;

public class VoteMessageTests
{
    [Theory]
    [InlineData("user123", "a")]
    [InlineData("user456", "b")]
    public void ParsesValidVote(string voterId, string choice)
    {
        string json = JsonConvert.SerializeObject(new
        {
            voter_id = voterId,
            vote = choice
        });

        var result = VoteMessage.Parse(json);

        Assert.Equal(voterId, result.voter_id);
        Assert.Equal(choice, result.vote);
    }

    [Fact]
    public void RejectsMalformedJson()
    {
        Assert.ThrowsAny<JsonException>(() =>
            VoteMessage.Parse("invalid-json")
        );
    }
}
