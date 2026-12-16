namespace Radish.Model.ViewModels;

public sealed record FarmVo(
    long VoRevision, string VoPlotState, string? VoCropKey, DateTime VoServerNowUtc,
    DateTime? VoPlantedAtUtc, DateTime? VoReadyAtUtc, int VoGrowSeconds, long VoSeedCount, long VoCropCount);

public sealed record FarmActionVo(
    string VoOperationId, string VoKind, long VoResultRevision, int VoSeedDelta, int VoCropDelta, DateTime VoOccurredAtUtc);

public sealed record FarmMutationVo(FarmVo VoFarm, FarmActionVo VoAction);
