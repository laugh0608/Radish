using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Microsoft.Extensions.Options;
using Moq;
using Radish.Api.Controllers;
using Radish.Common.HttpContextTool;
using Radish.Common.OptionTool;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;
using Radish.Shared.Constants;
using Xunit;

namespace Radish.Api.Tests.Controllers;

public class UserControllerProfileTest
{
    [Fact]
    public async Task GetPublicProfile_Should_Aggregate_Authoritative_Public_Pet_Card()
    {
        const string userPublicId = "usr_018f6b6f7c7d70008f8f8f8f8f8f8f8f";
        var user = new UserVo
        {
            Uuid = 1001,
            VoPublicId = userPublicId,
            VoUserName = "tester",
            VoDisplayName = "Tester",
            VoTenantId = 9
        };
        var petCard = new PetPublicCardVo
        {
            VoPublicId = "pet_018f6b6f7c7d70008f8f8f8f8f8f8f8f",
            VoName = "小萝卜",
            VoSpeciesKey = "radish",
            VoShapeKey = "sprout",
            VoGrowthStage = 2,
            VoMood = "happy"
        };
        var userService = new Mock<IUserService>(MockBehavior.Strict);
        userService
            .Setup(service => service.GetPublicUserByIdentifierAsync(userPublicId))
            .ReturnsAsync(user);
        var attachmentService = new Mock<IAttachmentService>(MockBehavior.Strict);
        attachmentService
            .Setup(service => service.GetLatestAvatarAssetAsync(1001))
            .ReturnsAsync((AttachmentAssetDto?)null);
        var adornmentService = new Mock<IUserAdornmentService>(MockBehavior.Strict);
        adornmentService
            .Setup(service => service.GetUserAdornmentAsync(1001))
            .ReturnsAsync((UserAdornmentVo?)null);
        var petService = new Mock<IPetService>(MockBehavior.Strict);
        petService
            .Setup(service => service.GetPublicCardAsync(1001, 9))
            .ReturnsAsync(petCard);
        var experienceService = new Mock<IExperienceService>(MockBehavior.Strict);
        experienceService
            .Setup(service => service.GetUserExperiencesAsync(
                It.Is<List<long>>(userIds => userIds.Count == 1 && userIds[0] == 1001)))
            .ReturnsAsync(new Dictionary<long, UserExperienceVo>
            {
                [1001] = new()
                {
                    VoUserId = 1001,
                    VoCurrentLevel = 0,
                    VoCurrentLevelName = "凡人"
                }
            });
        var controller = new UserController(
            userService.Object,
            Mock.Of<ICurrentUserAccessor>(),
            Mock.Of<IPostService>(),
            Mock.Of<ICommentService>(),
            Mock.Of<IUserBrowseHistoryService>(),
            Mock.Of<IUserTimePreferenceService>(),
            attachmentService.Object,
            Options.Create(new TimeOptions()),
            adornmentService.Object,
            petService.Object,
            experienceService.Object,
            CreateBadgeService());

        var result = await controller.GetPublicProfile(userPublicId);

        Assert.True(result.IsSuccess);
        var profile = Assert.IsType<UserPublicProfileVo>(result.ResponseData);
        Assert.Same(petCard, profile.VoPet);
        userService.VerifyAll();
        attachmentService.VerifyAll();
        adornmentService.VerifyAll();
        petService.VerifyAll();
    }

    [Fact]
    public async Task GetPublicProfile_ShouldExposeOnlySafePublicLevelProjection()
    {
        const string userPublicId = "usr_018f6b6f7c7d70008f8f8f8f8f8f8f8f";
        var userService = new Mock<IUserService>(MockBehavior.Strict);
        userService
            .Setup(service => service.GetPublicUserByIdentifierAsync(userPublicId))
            .ReturnsAsync(new UserVo
            {
                Uuid = 1001,
                VoPublicId = userPublicId,
                VoUserName = "tester",
                VoDisplayName = "Tester",
                VoTenantId = 9
            });
        var attachmentService = new Mock<IAttachmentService>(MockBehavior.Strict);
        attachmentService
            .Setup(service => service.GetLatestAvatarAssetAsync(1001))
            .ReturnsAsync((AttachmentAssetDto?)null);
        var adornmentService = new Mock<IUserAdornmentService>(MockBehavior.Strict);
        adornmentService
            .Setup(service => service.GetUserAdornmentAsync(1001))
            .ReturnsAsync((UserAdornmentVo?)null);
        var petService = new Mock<IPetService>(MockBehavior.Strict);
        petService
            .Setup(service => service.GetPublicCardAsync(1001, 9))
            .ReturnsAsync((PetPublicCardVo?)null);
        var experienceService = new Mock<IExperienceService>(MockBehavior.Strict);
        experienceService
            .Setup(service => service.GetUserExperiencesAsync(
                It.Is<List<long>>(userIds => userIds.Count == 1 && userIds[0] == 1001)))
            .ReturnsAsync(new Dictionary<long, UserExperienceVo>
            {
                [1001] = new()
                {
                    VoUserId = 1001,
                    VoCurrentLevel = 6,
                    VoCurrentLevelName = "化神",
                    VoTotalExp = 999999,
                    VoRank = 1,
                    VoExpFrozen = true
                }
            });
        var controller = new UserController(
            userService.Object,
            Mock.Of<ICurrentUserAccessor>(),
            Mock.Of<IPostService>(),
            Mock.Of<ICommentService>(),
            Mock.Of<IUserBrowseHistoryService>(),
            Mock.Of<IUserTimePreferenceService>(),
            attachmentService.Object,
            Options.Create(new TimeOptions()),
            adornmentService.Object,
            petService.Object,
            experienceService.Object,
            CreateBadgeService());

        var result = await controller.GetPublicProfile(userPublicId);

        var profile = Assert.IsType<UserPublicProfileVo>(result.ResponseData);
        Assert.Equal(6, profile.VoCurrentLevel);
        Assert.Equal("化神", profile.VoCurrentLevelName);
        Assert.DoesNotContain(
            typeof(UserPublicProfileVo).GetProperties(),
            property => property.Name.Contains("Exp", StringComparison.Ordinal) ||
                        property.Name.Contains("Rank", StringComparison.Ordinal) ||
                        property.Name.Contains("Frozen", StringComparison.Ordinal));
        experienceService.VerifyAll();
    }

    [Fact]
    public async Task UpdateMyProfile_ShouldDelegateDisplayNameChangeToUserService()
    {
        var userService = new Mock<IUserService>(MockBehavior.Strict);
        var currentUserAccessor = new Mock<ICurrentUserAccessor>(MockBehavior.Strict);
        currentUserAccessor
            .SetupGet(item => item.Current)
            .Returns(new CurrentUser
            {
                IsAuthenticated = true,
                UserId = 1001,
                UserName = "tester"
            });
        userService
            .Setup(item => item.UpdateMyProfileAsync(
                1001,
                It.Is<UpdateMyProfileDto>(request => request.UserName == " NewName "),
                It.Is<UserDisplayNameChangeContext>(context =>
                    context.OperatorUserId == 1001 &&
                    context.OperatorUserName == "tester" &&
                    context.Source == UserDisplayNameChangeSources.Profile &&
                    context.Reason == "用户个人资料修改")))
            .ReturnsAsync(true);

        var controller = new UserController(
            userService.Object,
            currentUserAccessor.Object,
            Mock.Of<IPostService>(),
            Mock.Of<ICommentService>(),
            Mock.Of<IUserBrowseHistoryService>(),
            Mock.Of<IUserTimePreferenceService>(),
            Mock.Of<IAttachmentService>(),
            Options.Create(new TimeOptions()),
            Mock.Of<IUserAdornmentService>(),
            Mock.Of<IPetService>(),
            Mock.Of<IExperienceService>(),
            CreateBadgeService());

        var result = await controller.UpdateMyProfile(new UpdateMyProfileDto
        {
            UserName = " NewName "
        });

        Assert.True(result.IsSuccess);
        Assert.Equal("更新成功", result.MessageInfo);
        userService.Verify(
            item => item.UpdateMyProfileAsync(
                1001,
                It.Is<UpdateMyProfileDto>(request => request.UserName == " NewName "),
                It.IsAny<UserDisplayNameChangeContext>()),
            Times.Once);
    }

    [Fact]
    public async Task UpdateMyProfile_ShouldExposeStableConcurrentChangeContract()
    {
        var userService = new Mock<IUserService>(MockBehavior.Strict);
        var currentUserAccessor = new Mock<ICurrentUserAccessor>(MockBehavior.Strict);
        currentUserAccessor
            .SetupGet(item => item.Current)
            .Returns(new CurrentUser
            {
                IsAuthenticated = true,
                UserId = 1001,
                UserName = "tester"
            });
        userService
            .Setup(item => item.UpdateMyProfileAsync(
                1001,
                It.IsAny<UpdateMyProfileDto>(),
                It.IsAny<UserDisplayNameChangeContext>()))
            .ThrowsAsync(new InvalidOperationException("个人资料已发生并发变化，请重新加载后重试"));

        var controller = new UserController(
            userService.Object,
            currentUserAccessor.Object,
            Mock.Of<IPostService>(),
            Mock.Of<ICommentService>(),
            Mock.Of<IUserBrowseHistoryService>(),
            Mock.Of<IUserTimePreferenceService>(),
            Mock.Of<IAttachmentService>(),
            Options.Create(new TimeOptions()),
            Mock.Of<IUserAdornmentService>(),
            Mock.Of<IPetService>(),
            Mock.Of<IExperienceService>(),
            CreateBadgeService());

        var result = await controller.UpdateMyProfile(new UpdateMyProfileDto { UserName = "NewName" });

        Assert.False(result.IsSuccess);
        Assert.Equal(409, result.StatusCode);
        Assert.Equal(UserSelfServiceErrorCodes.ProfileConcurrentChange, result.Code);
        Assert.Equal(
            UserSelfServiceErrorCodes.ResolveMessageKey(UserSelfServiceErrorCodes.ProfileConcurrentChange),
            result.MessageKey);
    }

    [Fact]
    public async Task ChangeMyLoginPassword_ShouldExposeStableCurrentPasswordContract()
    {
        var userService = new Mock<IUserService>(MockBehavior.Strict);
        var currentUserAccessor = new Mock<ICurrentUserAccessor>(MockBehavior.Strict);
        currentUserAccessor
            .SetupGet(item => item.Current)
            .Returns(new CurrentUser
            {
                IsAuthenticated = true,
                UserId = 1001,
                UserName = "tester"
            });
        userService
            .Setup(item => item.ChangeMyLoginPasswordAsync(1001, "wrong", "NewPassword1", "NewPassword1"))
            .ThrowsAsync(new InvalidOperationException("当前密码不正确"));

        var controller = new UserController(
            userService.Object,
            currentUserAccessor.Object,
            Mock.Of<IPostService>(),
            Mock.Of<ICommentService>(),
            Mock.Of<IUserBrowseHistoryService>(),
            Mock.Of<IUserTimePreferenceService>(),
            Mock.Of<IAttachmentService>(),
            Options.Create(new TimeOptions()),
            Mock.Of<IUserAdornmentService>(),
            Mock.Of<IPetService>(),
            Mock.Of<IExperienceService>(),
            CreateBadgeService());

        var result = await controller.ChangeMyLoginPassword(new ChangeMyLoginPasswordDto
        {
            CurrentPassword = "wrong",
            NewPassword = "NewPassword1",
            ConfirmPassword = "NewPassword1"
        });

        Assert.False(result.IsSuccess);
        Assert.Equal(400, result.StatusCode);
        Assert.Equal(UserSelfServiceErrorCodes.CurrentPasswordIncorrect, result.Code);
        Assert.Equal(
            UserSelfServiceErrorCodes.ResolveMessageKey(UserSelfServiceErrorCodes.CurrentPasswordIncorrect),
            result.MessageKey);
    }

    [Fact]
    public async Task UpdateMyTimePreference_ShouldExposeStableInvalidTimeZoneContract()
    {
        var controller = new UserController(
            Mock.Of<IUserService>(),
            Mock.Of<ICurrentUserAccessor>(),
            Mock.Of<IPostService>(),
            Mock.Of<ICommentService>(),
            Mock.Of<IUserBrowseHistoryService>(),
            Mock.Of<IUserTimePreferenceService>(),
            Mock.Of<IAttachmentService>(),
            Options.Create(new TimeOptions()),
            Mock.Of<IUserAdornmentService>(),
            Mock.Of<IPetService>(),
            Mock.Of<IExperienceService>(),
            CreateBadgeService());

        var result = await controller.UpdateMyTimePreference(new UpdateMyTimePreferenceDto
        {
            TimeZoneId = "Not A Time Zone"
        });

        Assert.False(result.IsSuccess);
        Assert.Equal(400, result.StatusCode);
        Assert.Equal(UserSelfServiceErrorCodes.TimeZoneInvalid, result.Code);
        Assert.Equal(
            UserSelfServiceErrorCodes.ResolveMessageKey(UserSelfServiceErrorCodes.TimeZoneInvalid),
            result.MessageKey);
    }

    [Theory]
    [InlineData(0, "已清空头像")]
    [InlineData(9001, "设置成功")]
    public async Task SetMyAvatar_Should_Delegate_Transactional_Association_To_AttachmentService(
        long attachmentId,
        string expectedMessage)
    {
        var currentUserAccessor = new Mock<ICurrentUserAccessor>(MockBehavior.Strict);
        currentUserAccessor
            .SetupGet(item => item.Current)
            .Returns(new CurrentUser
            {
                IsAuthenticated = true,
                UserId = 1001,
                UserName = "tester"
            });
        var attachmentService = new Mock<IAttachmentService>(MockBehavior.Strict);
        attachmentService
            .Setup(service => service.SetCurrentAvatarAsync(attachmentId, 1001, "tester"))
            .Returns(Task.CompletedTask);
        var controller = new UserController(
            Mock.Of<IUserService>(),
            currentUserAccessor.Object,
            Mock.Of<IPostService>(),
            Mock.Of<ICommentService>(),
            Mock.Of<IUserBrowseHistoryService>(),
            Mock.Of<IUserTimePreferenceService>(),
            attachmentService.Object,
            Options.Create(new TimeOptions()),
            Mock.Of<IUserAdornmentService>(),
            Mock.Of<IPetService>(),
            Mock.Of<IExperienceService>(),
            CreateBadgeService());

        var result = await controller.SetMyAvatar(new SetMyAvatarDto { AttachmentId = attachmentId });

        Assert.True(result.IsSuccess);
        Assert.Equal(expectedMessage, result.MessageInfo);
        attachmentService.VerifyAll();
    }
    private static ICommunityBadgeService CreateBadgeService()
    {
        var service = new Mock<ICommunityBadgeService>();
        service.Setup(item => item.GetPublicAsync(It.IsAny<long>(), It.IsAny<long>()))
            .ReturnsAsync(Array.Empty<PublicCommunityBadgeVo>());
        return service.Object;
    }

}
