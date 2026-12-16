namespace Radish.Common.LogTool;

[AttributeUsage(AttributeTargets.Class | AttributeTargets.Method)]
public sealed class SuppressAuditPayloadAttribute : Attribute;
