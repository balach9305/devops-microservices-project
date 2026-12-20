using Newtonsoft.Json;

namespace Worker
{
    public static class VoteMessage
    {
        public static (string voter_id, string vote) Parse(string json)
        {
            var data = JsonConvert.DeserializeAnonymousType(
                json,
                new { voter_id = "", vote = "" }
            );

            return (data.voter_id, data.vote);
        }
    }
}
