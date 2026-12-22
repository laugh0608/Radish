using System;
using System.Linq.Expressions;
using Radish.Model;

namespace Radish.Api.Tests.Services;

// SqlSugar 合并筛选条件时保留各自的参数实例，内存仓储执行前需统一绑定。
internal static class WikiDocumentTestQuery
{
    internal static Func<WikiDocument, bool> CompilePredicate(Expression<Func<WikiDocument, bool>> expression)
    {
        var parameter = Expression.Parameter(typeof(WikiDocument), "document");
        var body = new WikiDocumentParameterVisitor(parameter).Visit(expression.Body)!;
        return Expression.Lambda<Func<WikiDocument, bool>>(body, parameter).Compile();
    }

    private sealed class WikiDocumentParameterVisitor(ParameterExpression replacement) : ExpressionVisitor
    {
        protected override Expression VisitParameter(ParameterExpression node)
        {
            return node.Type == typeof(WikiDocument) ? replacement : base.VisitParameter(node);
        }
    }
}
