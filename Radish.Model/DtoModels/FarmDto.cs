namespace Radish.Model.DtoModels;

public sealed record FarmMutationDto(Guid OperationId, long ExpectedRevision);
