using Radish.Model;

namespace Radish.IRepository;

public interface IFarmRepository
{
    Task<FarmState?> GetStateAsync(long tenantId, long userId);
    Task LockPlotAsync(long plotId, long tenantId, long userId);
    Task<FarmAction?> GetActionAsync(long tenantId, long userId, string operationId);
    Task<bool> UpdatePlotAsync(FarmPlot plot, long expectedRevision);
    Task SetInventoryAsync(long tenantId, long userId, string itemKey, long quantity);
    Task AddActionAsync(FarmAction action);
}
