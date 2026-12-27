using System.Security.Cryptography;
using System.Text;
using Microsoft.Extensions.Options;
using Radish.Common.OptionTool;

namespace Radish.Service;

public sealed class IntegrationApiKeySecretHasher(IOptions<IntegrationApiKeyOptions> configured)
{
    private const string Prefix = "rdk_";
    private const int KeyIdLength = 24;
    private const int SecretLength = 43;
    private readonly IntegrationApiKeyOptions _options = configured.Value;

    public static bool ValidateOptions(IntegrationApiKeyOptions options) =>
        options.RequestsPerMinute is >= 1 and <= 10_000 &&
        (!options.Enabled || options.ActiveValidationKeyId is { Length: > 0 } active &&
            options.ValidationKeys.ContainsKey(active) &&
            options.ValidationKeys.All(pair => pair.Key.Length is >= 1 and <= 48 && IsValidValidationKey(pair.Value)));

    public (string KeyId, string Secret, string ValidationKeyId, string SecretHash) Generate()
    {
        var validationKeyId = _options.ActiveValidationKeyId!;
        var keyId = Convert.ToHexStringLower(RandomNumberGenerator.GetBytes(KeyIdLength / 2));
        var encodedSecret = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32))
            .TrimEnd('=').Replace('+', '-').Replace('/', '_');
        var secret = $"{Prefix}{keyId}.{encodedSecret}";
        return (keyId, secret, validationKeyId, Convert.ToHexString(ComputeHash(validationKeyId, secret)));
    }

    public static string? ReadKeyId(string? secret)
    {
        if (secret?.Length != Prefix.Length + KeyIdLength + 1 + SecretLength ||
            !secret.StartsWith(Prefix, StringComparison.Ordinal) || secret[Prefix.Length + KeyIdLength] != '.')
            return null;

        var keyId = secret.Substring(Prefix.Length, KeyIdLength);
        return keyId.All(character => character is >= '0' and <= '9' or >= 'a' and <= 'f') ? keyId : null;
    }

    public bool Matches(string validationKeyId, string expectedHash, string suppliedSecret)
    {
        if (!_options.ValidationKeys.ContainsKey(validationKeyId) ||
            expectedHash.Length != 64 || !expectedHash.All(char.IsAsciiHexDigit))
            return false;

        return CryptographicOperations.FixedTimeEquals(
            Convert.FromHexString(expectedHash), ComputeHash(validationKeyId, suppliedSecret));
    }

    private byte[] ComputeHash(string keyId, string secret)
    {
        var key = Convert.FromBase64String(_options.ValidationKeys[keyId]);
        var data = Encoding.UTF8.GetBytes(secret);
        try
        {
            return HMACSHA256.HashData(key, data);
        }
        finally
        {
            CryptographicOperations.ZeroMemory(key);
            CryptographicOperations.ZeroMemory(data);
        }
    }

    private static bool IsValidValidationKey(string value)
    {
        Span<byte> buffer = stackalloc byte[64];
        var valid = Convert.TryFromBase64String(value, buffer, out var written) && written >= 32;
        CryptographicOperations.ZeroMemory(buffer);
        return valid;
    }
}
