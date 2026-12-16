using System;
using System.Collections.Generic;
using System.Linq.Expressions;
using System.Threading.Tasks;
using Microsoft.Extensions.Options;
using Moq;
using Radish.Common.CacheTool;
using Radish.Common.OptionTool;
using Radish.IRepository.Base;
using Radish.IService;
using Radish.Model;
using Radish.Service;
using SqlSugar;
using Shouldly;
using Xunit;

namespace Radish.Api.Tests.Services;

/// <summary>
/// 评论编辑历史与限制规则测试
/// </summary>
public class CommentEditHistoryServiceTest
{
    private static readonly DateTimeOffset Now = new(2026, 12, 12, 10, 0, 0, TimeSpan.Zero);

    private sealed class FixedClock : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => Now;
    }

    [Theory(DisplayName = "评论编辑按 UTC 计算，恰好五分钟仍可保存")]
    [InlineData(DateTimeKind.Utc, TimeSpan.TicksPerMinute, false, true)]
    [InlineData(DateTimeKind.Unspecified, TimeSpan.TicksPerMinute, false, true)]
    [InlineData(DateTimeKind.Local, TimeSpan.TicksPerMinute, false, true)]
    [InlineData(DateTimeKind.Unspecified, 5 * TimeSpan.TicksPerMinute, false, true)]
    [InlineData(DateTimeKind.Unspecified, 5 * TimeSpan.TicksPerMinute + 1, false, false)]
    [InlineData(DateTimeKind.Utc, 6 * TimeSpan.TicksPerMinute, false, false)]
    [InlineData(DateTimeKind.Local, 6 * TimeSpan.TicksPerMinute, false, false)]
    [InlineData(DateTimeKind.Unspecified, 6 * TimeSpan.TicksPerMinute, true, false)]
    public async Task UpdateCommentAsync_ShouldUseUtcForWindowAndModification(
        DateTimeKind kind, long ageTicks, bool isAdmin, bool expectedSuccess)
    {
        var createdUtc = Now.UtcDateTime.AddTicks(-ageTicks);
        var comment = new Comment
        {
            Id = 1005,
            PostId = 2005,
            AuthorId = 3005,
            Content = "old-content",
            ContentRevision = 1,
            CreateTime = kind == DateTimeKind.Local
                ? createdUtc.ToLocalTime()
                : DateTime.SpecifyKind(createdUtc, kind)
        };
        var repository = new Mock<IBaseRepository<Comment>>();
        repository.Setup(r => r.QueryByIdAsync(comment.Id)).ReturnsAsync(comment);
        repository.Setup(r => r.UpdateColumnsAsync(
            It.IsAny<Expression<Func<Comment, Comment>>>(),
            It.IsAny<Expression<Func<Comment, bool>>>())).ReturnsAsync(1);

        var service = new CommentService(
            repository.Object,
            Mock.Of<IBaseRepository<UserCommentLike>>(),
            Mock.Of<IBaseRepository<CommentHighlight>>(),
            Mock.Of<IPostService>(),
            Mock.Of<ICaching>(),
            Mock.Of<ICoinRewardService>(),
            Mock.Of<INotificationService>(),
            Mock.Of<INotificationDedupService>(),
            Mock.Of<IExperienceService>(),
            Mock.Of<IAttachmentUrlResolver>(),
            Options.Create(new CommentHighlightOptions()),
            Mock.Of<IBaseRepository<CommentEditHistory>>(),
            Options.Create(new ForumEditHistoryOptions
            {
                Comment = new ForumCommentEditHistoryOptions { EditWindowMinutes = 5, MaxEditCount = 3 },
                AdminOverride = new ForumEditHistoryAdminOverrideOptions { BypassCommentEditWindow = false }
            }),
            CreateDefaultSystemSettingProvider(),
            timeProvider: new FixedClock());

        var (success, message) = await service.UpdateCommentAsync(
            comment.Id, "new-content", comment.AuthorId, "test-user", isAdmin);

        success.ShouldBe(expectedSuccess);
        message.ShouldBe(expectedSuccess ? "编辑成功" : "评论发布超过5分钟，无法编辑");
        comment.Content.ShouldBe(expectedSuccess ? "new-content" : "old-content");
        comment.ContentRevision.ShouldBe(expectedSuccess ? 2 : 1);
        comment.EditCount.ShouldBe(expectedSuccess ? 1 : 0);
        if (expectedSuccess)
        {
            comment.ModifyTime.ShouldBe(Now.UtcDateTime);
            comment.ModifyTime?.Kind.ShouldBe(DateTimeKind.Utc);
        }
        else
        {
            comment.ModifyTime.ShouldBeNull();
        }
        repository.Verify(r => r.UpdateColumnsAsync(
            It.IsAny<Expression<Func<Comment, Comment>>>(),
            It.IsAny<Expression<Func<Comment, bool>>>()), expectedSuccess ? Times.Once() : Times.Never());
    }

    [Fact(DisplayName = "评论内容无变化时不应写入编辑历史")]
    public async Task UpdateCommentAsync_ShouldSkipHistoryAndUpdate_WhenContentIsUnchanged()
    {
        var commentRepository = new Mock<IBaseRepository<Comment>>();
        var userCommentLikeRepository = new Mock<IBaseRepository<UserCommentLike>>();
        var highlightRepository = new Mock<IBaseRepository<CommentHighlight>>();
        var commentEditHistoryRepository = new Mock<IBaseRepository<CommentEditHistory>>();
        var postService = new Mock<IPostService>();
        var caching = new Mock<ICaching>();
        var coinRewardService = new Mock<ICoinRewardService>();
        var notificationService = new Mock<INotificationService>();
        var dedupService = new Mock<INotificationDedupService>();
        var experienceService = new Mock<IExperienceService>();
        var attachmentUrlResolver = new Mock<IAttachmentUrlResolver>();

        var comment = new Comment
        {
            Id = 1001,
            PostId = 2001,
            AuthorId = 3001,
            AuthorName = "test-user",
            Content = "old-content",
            EditCount = 2,
            CreateTime = Now.UtcDateTime.AddMinutes(-1),
            IsDeleted = false,
            TenantId = 1
        };

        commentRepository
            .Setup(r => r.QueryByIdAsync(comment.Id))
            .ReturnsAsync(comment);

        var service = new CommentService(
            commentRepository.Object,
            userCommentLikeRepository.Object,
            highlightRepository.Object,
            postService.Object,
            caching.Object,
            coinRewardService.Object,
            notificationService.Object,
            dedupService.Object,
            experienceService.Object,
            attachmentUrlResolver.Object,
            Options.Create(new CommentHighlightOptions()),
            commentEditHistoryRepository.Object,
            Options.Create(new ForumEditHistoryOptions
            {
                Enable = true,
                Comment = new ForumCommentEditHistoryOptions
                {
                    EnableHistory = true,
                    MaxEditCount = 2,
                    HistorySaveEditCount = 2,
                    MaxHistoryRecords = 2,
                    EditWindowMinutes = 5
                }
            }),
            CreateDefaultSystemSettingProvider(),
            timeProvider: new FixedClock());

        var (success, message) = await service.UpdateCommentAsync(
            comment.Id,
            " old-content ",
            comment.AuthorId,
            "test-user",
            isAdmin: false);

        success.ShouldBeTrue();
        message.ShouldContain("内容没有变化");
        commentEditHistoryRepository.Verify(
            repository => repository.QueryCountAsync(It.IsAny<Expression<Func<CommentEditHistory, bool>>?>()),
            Times.Never);
        commentEditHistoryRepository.Verify(
            repository => repository.AddAsync(It.IsAny<CommentEditHistory>()),
            Times.Never);
        commentRepository.Verify(repository => repository.UpdateAsync(It.IsAny<Comment>()), Times.Never);
    }

    [Fact(DisplayName = "普通用户超过次数上限应失败")]
    public async Task UpdateCommentAsync_ShouldFail_WhenReachMaxEditCount_ForNormalUser()
    {
        // Arrange

        var commentRepository = new Mock<IBaseRepository<Comment>>();
        var userCommentLikeRepository = new Mock<IBaseRepository<UserCommentLike>>();
        var highlightRepository = new Mock<IBaseRepository<CommentHighlight>>();
        var commentEditHistoryRepository = new Mock<IBaseRepository<CommentEditHistory>>();
        var postService = new Mock<IPostService>();
        var caching = new Mock<ICaching>();
        var coinRewardService = new Mock<ICoinRewardService>();
        var notificationService = new Mock<INotificationService>();
        var dedupService = new Mock<INotificationDedupService>();
        var experienceService = new Mock<IExperienceService>();
        var attachmentUrlResolver = new Mock<IAttachmentUrlResolver>();

        var comment = new Comment
        {
            Id = 1001,
            PostId = 2001,
            AuthorId = 3001,
            AuthorName = "test-user",
            Content = "old-content",
            EditCount = 2,
            CreateTime = Now.UtcDateTime.AddMinutes(-1),
            IsDeleted = false,
            TenantId = 1
        };

        commentRepository
            .Setup(r => r.QueryByIdAsync(comment.Id))
            .ReturnsAsync(comment);

        commentEditHistoryRepository
            .Setup(r => r.QueryCountAsync(It.IsAny<System.Linq.Expressions.Expression<Func<CommentEditHistory, bool>>?>()))
            .ReturnsAsync(2);

        var editOptions = new ForumEditHistoryOptions
        {
            Enable = true,
            Comment = new ForumCommentEditHistoryOptions
            {
                EnableHistory = true,
                MaxEditCount = 2,
                HistorySaveEditCount = 2,
                MaxHistoryRecords = 2,
                EditWindowMinutes = 5
            },
            AdminOverride = new ForumEditHistoryAdminOverrideOptions
            {
                BypassEditCountLimit = true,
                BypassCommentEditWindow = true
            }
        };

        var highlightOptions = new CommentHighlightOptions();

        var service = new CommentService(
            commentRepository.Object,
            userCommentLikeRepository.Object,
            highlightRepository.Object,
            postService.Object,
            caching.Object,
            coinRewardService.Object,
            notificationService.Object,
            dedupService.Object,
            experienceService.Object,
            attachmentUrlResolver.Object,
            Options.Create(highlightOptions),
            commentEditHistoryRepository.Object,
            Options.Create(editOptions),
            CreateDefaultSystemSettingProvider(),
            timeProvider: new FixedClock());

        // Act
        var (success, message) = await service.UpdateCommentAsync(comment.Id, "new-content", comment.AuthorId, "test-user", isAdmin: false);

        // Assert
        success.ShouldBeFalse();
        message.ShouldContain("编辑次数已达上限");
        commentRepository.Verify(
            r => r.UpdateColumnsAsync(
                It.IsAny<Expression<Func<Comment, Comment>>>(),
                It.IsAny<Expression<Func<Comment, bool>>>()),
            Times.Never);
    }

    [Fact(DisplayName = "历史保存次数不足时仍应按编辑次数上限拦截")]
    public async Task UpdateCommentAsync_ShouldFail_WhenEditCountReachedEvenIfHistoryCountLower()
    {
        var commentRepository = new Mock<IBaseRepository<Comment>>();
        var userCommentLikeRepository = new Mock<IBaseRepository<UserCommentLike>>();
        var highlightRepository = new Mock<IBaseRepository<CommentHighlight>>();
        var commentEditHistoryRepository = new Mock<IBaseRepository<CommentEditHistory>>();
        var postService = new Mock<IPostService>();
        var caching = new Mock<ICaching>();
        var coinRewardService = new Mock<ICoinRewardService>();
        var notificationService = new Mock<INotificationService>();
        var dedupService = new Mock<INotificationDedupService>();
        var experienceService = new Mock<IExperienceService>();
        var attachmentUrlResolver = new Mock<IAttachmentUrlResolver>();

        var comment = new Comment
        {
            Id = 1003,
            PostId = 2003,
            AuthorId = 3003,
            AuthorName = "test-user",
            Content = "old-content",
            CreateTime = Now.UtcDateTime.AddMinutes(-1),
            IsDeleted = false,
            TenantId = 1,
            EditCount = 3
        };

        commentRepository
            .Setup(r => r.QueryByIdAsync(comment.Id))
            .ReturnsAsync(comment);

        commentEditHistoryRepository
            .Setup(r => r.QueryCountAsync(It.IsAny<Expression<Func<CommentEditHistory, bool>>?>()))
            .ReturnsAsync(1);

        var editOptions = new ForumEditHistoryOptions
        {
            Enable = true,
            Comment = new ForumCommentEditHistoryOptions
            {
                EnableHistory = true,
                MaxEditCount = 3,
                HistorySaveEditCount = 1,
                MaxHistoryRecords = 1,
                EditWindowMinutes = 5
            },
            AdminOverride = new ForumEditHistoryAdminOverrideOptions
            {
                BypassEditCountLimit = true,
                BypassCommentEditWindow = true
            }
        };

        var service = new CommentService(
            commentRepository.Object,
            userCommentLikeRepository.Object,
            highlightRepository.Object,
            postService.Object,
            caching.Object,
            coinRewardService.Object,
            notificationService.Object,
            dedupService.Object,
            experienceService.Object,
            attachmentUrlResolver.Object,
            Options.Create(new CommentHighlightOptions()),
            commentEditHistoryRepository.Object,
            Options.Create(editOptions),
            CreateDefaultSystemSettingProvider(),
            timeProvider: new FixedClock());

        var (success, message) = await service.UpdateCommentAsync(comment.Id, "new-content", comment.AuthorId, "test-user", isAdmin: false);

        success.ShouldBeFalse();
        message.ShouldContain("编辑次数已达上限");
        commentRepository.Verify(r => r.UpdateAsync(It.IsAny<Comment>()), Times.Never);
    }

    [Fact(DisplayName = "管理员可越过次数与时间窗口限制")]
    public async Task UpdateCommentAsync_ShouldSucceed_WhenAdminBypassEnabled()
    {
        // Arrange

        var commentRepository = new Mock<IBaseRepository<Comment>>();
        var userCommentLikeRepository = new Mock<IBaseRepository<UserCommentLike>>();
        var highlightRepository = new Mock<IBaseRepository<CommentHighlight>>();
        var commentEditHistoryRepository = new Mock<IBaseRepository<CommentEditHistory>>();
        var postService = new Mock<IPostService>();
        var caching = new Mock<ICaching>();
        var coinRewardService = new Mock<ICoinRewardService>();
        var notificationService = new Mock<INotificationService>();
        var dedupService = new Mock<INotificationDedupService>();
        var experienceService = new Mock<IExperienceService>();
        var attachmentUrlResolver = new Mock<IAttachmentUrlResolver>();

        var comment = new Comment
        {
            Id = 1002,
            PostId = 2002,
            AuthorId = 3002,
            AuthorName = "original-author",
            Content = "old-content",
            CreateTime = Now.UtcDateTime.AddMinutes(-30),
            IsDeleted = false,
            TenantId = 1
        };

        commentRepository
            .Setup(r => r.QueryByIdAsync(comment.Id))
            .ReturnsAsync(comment);

        commentRepository
            .Setup(r => r.UpdateColumnsAsync(
                It.IsAny<Expression<Func<Comment, Comment>>>(),
                It.IsAny<Expression<Func<Comment, bool>>>()))
            .ReturnsAsync(1);

        commentEditHistoryRepository
            .Setup(r => r.QueryCountAsync(It.IsAny<System.Linq.Expressions.Expression<Func<CommentEditHistory, bool>>?>()))
            .ReturnsAsync(100);

        commentEditHistoryRepository
            .Setup(r => r.AddAsync(It.IsAny<CommentEditHistory>()))
            .ReturnsAsync(1L);

        commentEditHistoryRepository
            .Setup(r => r.QueryWithOrderAsync(
                It.IsAny<System.Linq.Expressions.Expression<Func<CommentEditHistory, bool>>?>(),
                It.IsAny<System.Linq.Expressions.Expression<Func<CommentEditHistory, object>>>(),
                It.IsAny<SqlSugar.OrderByType>(),
                It.IsAny<int>()))
            .ReturnsAsync(new List<CommentEditHistory>());

        var editOptions = new ForumEditHistoryOptions
        {
            Enable = true,
            Comment = new ForumCommentEditHistoryOptions
            {
                EnableHistory = true,
                MaxEditCount = 1,
                HistorySaveEditCount = 1,
                MaxHistoryRecords = 1,
                EditWindowMinutes = 5
            },
            AdminOverride = new ForumEditHistoryAdminOverrideOptions
            {
                BypassEditCountLimit = true,
                BypassCommentEditWindow = true
            }
        };

        var highlightOptions = new CommentHighlightOptions();

        var service = new CommentService(
            commentRepository.Object,
            userCommentLikeRepository.Object,
            highlightRepository.Object,
            postService.Object,
            caching.Object,
            coinRewardService.Object,
            notificationService.Object,
            dedupService.Object,
            experienceService.Object,
            attachmentUrlResolver.Object,
            Options.Create(highlightOptions),
            commentEditHistoryRepository.Object,
            Options.Create(editOptions),
            CreateDefaultSystemSettingProvider(),
            timeProvider: new FixedClock());

        // Act
        var (success, message) = await service.UpdateCommentAsync(comment.Id, "new-content", comment.AuthorId, "admin-user", isAdmin: true);

        // Assert
        success.ShouldBeTrue();
        message.ShouldBe("编辑成功");
        commentRepository.Verify(
            r => r.UpdateColumnsAsync(
                It.IsAny<Expression<Func<Comment, Comment>>>(),
                It.IsAny<Expression<Func<Comment, bool>>>()),
            Times.Once);
    }

    [Fact(DisplayName = "评论超过系统设置最大长度应失败")]
    public async Task UpdateCommentAsync_ShouldFail_WhenContentExceedsConfiguredMaxLength()
    {
        var commentRepository = new Mock<IBaseRepository<Comment>>();
        var userCommentLikeRepository = new Mock<IBaseRepository<UserCommentLike>>();
        var highlightRepository = new Mock<IBaseRepository<CommentHighlight>>();
        var commentEditHistoryRepository = new Mock<IBaseRepository<CommentEditHistory>>();
        var postService = new Mock<IPostService>();
        var caching = new Mock<ICaching>();
        var coinRewardService = new Mock<ICoinRewardService>();
        var notificationService = new Mock<INotificationService>();
        var dedupService = new Mock<INotificationDedupService>();
        var experienceService = new Mock<IExperienceService>();
        var attachmentUrlResolver = new Mock<IAttachmentUrlResolver>();

        var comment = new Comment
        {
            Id = 1004,
            PostId = 2001,
            AuthorId = 3001,
            AuthorName = "test-user",
            Content = "old-content",
            CreateTime = Now.UtcDateTime,
            IsDeleted = false,
            TenantId = 1
        };

        commentRepository
            .Setup(r => r.QueryByIdAsync(comment.Id))
            .ReturnsAsync(comment);

        commentEditHistoryRepository
            .Setup(r => r.QueryCountAsync(It.IsAny<Expression<Func<CommentEditHistory, bool>>?>()))
            .ReturnsAsync(0);

        var editOptions = new ForumEditHistoryOptions
        {
            Enable = true,
            Comment = new ForumCommentEditHistoryOptions
            {
                EnableHistory = true,
                MaxEditCount = 2,
                HistorySaveEditCount = 2,
                MaxHistoryRecords = 2,
                EditWindowMinutes = 5
            },
            AdminOverride = new ForumEditHistoryAdminOverrideOptions
            {
                BypassEditCountLimit = true,
                BypassCommentEditWindow = true
            }
        };

        var service = new CommentService(
            commentRepository.Object,
            userCommentLikeRepository.Object,
            highlightRepository.Object,
            postService.Object,
            caching.Object,
            coinRewardService.Object,
            notificationService.Object,
            dedupService.Object,
            experienceService.Object,
            attachmentUrlResolver.Object,
            Options.Create(new CommentHighlightOptions()),
            commentEditHistoryRepository.Object,
            Options.Create(editOptions),
            CreateDefaultSystemSettingProvider(commentBodyMaxLength: 3),
            timeProvider: new FixedClock());

        var (success, message) = await service.UpdateCommentAsync(comment.Id, "超过长度", comment.AuthorId, "test-user", isAdmin: false);

        success.ShouldBeFalse();
        message.ShouldBe("评论内容不能超过 3 个字符");
        commentRepository.Verify(r => r.UpdateAsync(It.IsAny<Comment>()), Times.Never);
    }

    private static ISystemSettingProvider CreateDefaultSystemSettingProvider(int? commentBodyMaxLength = null)
    {
        var provider = new Mock<ISystemSettingProvider>();
        provider
            .Setup(item => item.GetInt32Async(SystemConfigDefaults.CommentBodyMinLengthKey))
            .ReturnsAsync(int.Parse(SystemConfigDefaults.DefaultCommentBodyMinLength));
        provider
            .Setup(item => item.GetInt32Async(SystemConfigDefaults.CommentBodyMaxLengthKey))
            .ReturnsAsync(commentBodyMaxLength ?? int.Parse(SystemConfigDefaults.DefaultCommentBodyMaxLength));

        return provider.Object;
    }
}
