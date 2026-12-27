const backendImpactRuleGroups = [
  {
    key: 'backend-runtime',
    label: '后端宿主 / 服务 / 数据模型',
    exactPaths: [
      'Radish.slnx',
      'Directory.Build.props',
      'Directory.Build.targets',
      'appsettings.Shared.json',
    ],
    pathPrefixes: [
      'src/Radish.Api/',
      'src/Radish.Auth/',
      'src/Radish.Gateway/',
      'src/Radish.DbMigrate/',
      'src/Radish.Service/',
      'src/Radish.IService/',
      'src/Radish.Repository/',
      'src/Radish.IRepository/',
      'src/Radish.Model/',
      'src/Radish.Core/',
      'src/Radish.Common/',
      'src/Radish.Extension/',
      'src/Radish.Extension.Log/',
      'src/Radish.Infrastructure/',
      'src/Radish.Shared/',
      'tests/Radish.Api.Tests/',
      'Lib/radish.lib/',
      'clients/radish.flutter/assets/fonts/noto/',
    ],
  },
  {
    key: 'backend-ci-asset',
    label: '后端门禁资产',
    exactPaths: [
      'scripts/changed-files.mjs',
      'scripts/backend-impact-rules.mjs',
      'scripts/check-backend-impact.mjs',
      'scripts/dotnet-command.mjs',
      'scripts/process-runner.mjs',
      'scripts/validate-backend-regression.mjs',
      'scripts/validate-ci.mjs',
      'scripts/build-native-images.mjs',
      'scripts/validate-native-images.mjs',
      'scripts/check-native-image-docker.mjs',
      '.github/workflows/native-images.yml',
      'package.json',
      '.github/workflows/candidate-quality.yml',
      '.github/workflows/repo-quality.yml',
    ],
    pathPrefixes: [],
  },
];

const backendImpactRuleGroupsByKey = new Map(
  backendImpactRuleGroups.map((ruleGroup) => [ruleGroup.key, ruleGroup])
);

function normalizePath(filePath) {
  return filePath.replace(/\\/g, '/');
}

function getBackendImpactReasonKeys(filePath) {
  const normalized = normalizePath(filePath);

  return backendImpactRuleGroups
    .filter(
      (ruleGroup) =>
        ruleGroup.exactPaths.includes(normalized) ||
        ruleGroup.pathPrefixes.some((prefix) => normalized.startsWith(prefix))
    )
    .map((ruleGroup) => ruleGroup.key);
}

function getBackendImpactReasons(filePath) {
  return getBackendImpactReasonKeys(filePath)
    .map((key) => backendImpactRuleGroupsByKey.get(key))
    .filter(Boolean);
}

function isBackendImpacted(filePath) {
  return getBackendImpactReasonKeys(filePath).length > 0;
}

function collectBackendImpactDetails(files) {
  return files
    .map(normalizePath)
    .filter((file, index, list) => list.indexOf(file) === index)
    .map((file) => ({
      file,
      reasons: getBackendImpactReasons(file),
    }))
    .filter((detail) => detail.reasons.length > 0);
}

function collectBackendImpactMatches(files) {
  return collectBackendImpactDetails(files).map((detail) => detail.file);
}

function collectBackendImpactReasonGroups(files) {
  const details = collectBackendImpactDetails(files);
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

export {
  backendImpactRuleGroups,
  backendImpactRuleGroupsByKey,
  collectBackendImpactDetails,
  collectBackendImpactMatches,
  collectBackendImpactReasonGroups,
  getBackendImpactReasonKeys,
  getBackendImpactReasons,
  isBackendImpacted,
  normalizePath,
};
