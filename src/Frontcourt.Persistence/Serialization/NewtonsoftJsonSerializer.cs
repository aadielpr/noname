using System;
using System.Globalization;
using Frontcourt.Core.Persistence;
using Newtonsoft.Json;

namespace Frontcourt.Persistence
{
    public sealed class NewtonsoftJsonSerializer : IJsonSerializer
    {
        private static readonly JsonSerializerSettings DefaultSettings = new JsonSerializerSettings
        {
            Formatting = Formatting.None,
            Culture = CultureInfo.InvariantCulture,
            NullValueHandling = NullValueHandling.Include,
            MissingMemberHandling = MissingMemberHandling.Ignore
        };

        public string Serialize<T>(T value)
        {
            if (value == null)
            {
                throw new ArgumentNullException(nameof(value));
            }

            return JsonConvert.SerializeObject(value, DefaultSettings);
        }

        public T Deserialize<T>(string json)
        {
            if (json == null)
            {
                throw new ArgumentNullException(nameof(json));
            }

            if (string.IsNullOrWhiteSpace(json))
            {
                throw new ArgumentException("JSON payload cannot be empty or whitespace.", nameof(json));
            }

            var result = JsonConvert.DeserializeObject<T>(json, DefaultSettings);
            if (result == null)
            {
                throw new InvalidOperationException($"Deserializing JSON payload as '{typeof(T).FullName}' returned null.");
            }

            return result;
        }
    }
}
