const identityImpactRuleGroups = [
  {
    key: 'identity-runtime',
    label: '身份运行时入口',
    exactPaths: [],
    pathPrefixes: ['src/Radish.Common/HttpContextTool/'],
  },
  {
    key: 'auth-protocol-output',
    label: 'Auth 协议输出',
    exactPaths: [
      'src/Radish.Auth/Controllers/AccountController.cs',
      'src/Radish.Auth/Controllers/AuthorizationController.cs',
      'src/Radish.Auth/Controllers/UserInfoController.cs',
    ],
    pathPrefixes: [],
  },
  {
    key: 'official-consumer',
    label: '官方协议消费者 / Token 解析',
    exactPaths: [
      'frontend/radish.http/src/oidc-callback.ts',
      'tests/Radish.Api.Tests/HttpTest/Radish.Api.AuthFlow.http',
    ],
    pathPrefixes: [
      'frontend/radish.client/src/services/',
      'frontend/radish.console/src/services/',
      'frontend/radish.console/src/pages/OidcCallback/',
    ],
  },
  {
    key: 'default-flow-asset',
    label: '默认执行面文档 / 门禁资产',
    exactPaths: [
      'scripts/check-identity-claims.mjs',
      'scripts/check-identity-impact.mjs',
      'scripts/check-identity-impact-self-test.mjs',
      'scripts/check-long-id-safety.mjs',
      'scripts/changed-files.mjs',
      'scripts/identity-impact-rules.mjs',
      'scripts/validate-identity-regression.mjs',
      'package.json',
      '.github/workflows/repo-quality.yml',
      'docs/architecture/identity-claim-convergence.md',
      'docs/architecture/id-and-federation-roadmap.md',
    ],
    pathPrefixes: [
      'docs/guide/identity-claim-',
      'docs/architecture/identity-claim-',
    ],
  },
  {
    key: 'external-long-id-contract',
    label: '外部 LongId 字符串安全边界',
    exactPaths: [
      'frontend/radish.client/src/utils/longId.ts',
      'frontend/radish.console/src/api/moderationApi.ts',
      'frontend/radish.console/src/pages/Moderation/ModerationPage.tsx',
      'frontend/radish.console/src/pages/Moderation/moderationPageHelpers.ts',
      'frontend/radish.console/src/pages/Moderation/moderationPageColumns.tsx',
      'clients/radish.flutter/lib/features/forum/data/forum_repository.dart',
    ],
    pathPrefixes: [
      'frontend/radish.client/src/api/',
      'frontend/radish.client/src/public/',
      'frontend/radish.console/src/api/',
      'clients/radish.flutter/lib/features/',
    ],
  },
];

const identityImpactRuleGroupsByKey = new Map(
  identityImpactRuleGroups.map((ruleGroup) => [ruleGroup.key, ruleGroup])
);

const identityImpactExactPaths = new Set(
  identityImpactRuleGroups.flatMap((ruleGroup) => ruleGroup.exactPaths)
);

const identityImpactPathPrefixes = identityImpactRuleGroups.flatMap(
  (ruleGroup) => ruleGroup.pathPrefixes
);

function normalizePath(filePath) {
  return filePath.replace(/\\/g, '/');
}

function getIdentityImpactReasonKeys(filePath) {
  const normalized = normalizePath(filePath);

  return identityImpactRuleGroups
    .filter(
      (ruleGroup) =>
        ruleGroup.exactPaths.includes(normalized) ||
        ruleGroup.pathPrefixes.some((prefix) => normalized.startsWith(prefix))
    )
    .map((ruleGroup) => ruleGroup.key);
}

function getIdentityImpactReasons(filePath) {
  return getIdentityImpactReasonKeys(filePath)
    .map((key) => identityImpactRuleGroupsByKey.get(key))
    .filter(Boolean);
}

function isIdentityImpacted(filePath) {
  return getIdentityImpactReasonKeys(filePath).length > 0;
}

function collectIdentityImpactDetails(files) {
  return files
    .map(normalizePath)
    .filter((file, index, list) => list.indexOf(file) === index)
    .map((file) => ({
      file,
      reasons: getIdentityImpactReasons(file),
    }))
    .filter((detail) => detail.reasons.length > 0);
}

function collectIdentityImpactMatches(files) {
  return collectIdentityImpactDetails(files).map((detail) => detail.file);
}

function collectIdentityImpactReasonGroups(files) {
  const details = collectIdentityImpactDetails(files);
  const reasonGroups = new Map();

  for (const detail of details) {
    for (const reason of detail.reasons) {
      if (!reasonGroups.has(reason.key)) {
        reasonGroups.set(reason.key, {
          key: reason.key,
          label: reason.label,
          files: [],
        });
      }

      reasonGroups.get(reason.key).files.push(detail.file);
    }
  }

  return Array.from(reasonGroups.values());
}

function collectIdentityImpactReasonSummaries(files) {
  return collectIdentityImpactReasonGroups(files).map((reasonGroup) => reasonGroup.label);
}

export {
  collectIdentityImpactDetails,
  collectIdentityImpactMatches,
  collectIdentityImpactReasonGroups,
  collectIdentityImpactReasonSummaries,
  identityImpactExactPaths,
  identityImpactPathPrefixes,
  identityImpactRuleGroups,
  identityImpactRuleGroupsByKey,
  getIdentityImpactReasonKeys,
  getIdentityImpactReasons,
  isIdentityImpacted,
  normalizePath,
};
