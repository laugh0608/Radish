using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;

namespace Radish.IService;

public interface IFarmService
{
    Task<FarmVo> GetMineAsync(long tenantId, long userId);
    Task<FarmMutationVo> ApplyAsync(long tenantId, long userId, FarmActionKind kind, FarmMutationDto request);
}
