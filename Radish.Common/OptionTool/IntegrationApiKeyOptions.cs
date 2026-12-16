namespace Radish.Common.OptionTool;

public sealed class IntegrationApiKeyOptions
{
    public const string SectionName = "IntegrationApiKeys";

    public bool Enabled { get; set; }
    public int RequestsPerMinute { get; set; } = 60;
    public string? ActiveValidationKeyId { get; set; }
    public Dictionary<string, string> ValidationKeys { get; set; } = new(StringComparer.Ordinal);
}
