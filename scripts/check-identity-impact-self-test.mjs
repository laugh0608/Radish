import process from 'node:process';

import {
  collectIdentityImpactDetails,
  collectIdentityImpactMatches,
  collectIdentityImpactReasonGroups,
} from './identity-impact-rules.mjs';

const positiveCases = [
  { file: 'src/Radish.Auth/Controllers/AccountController.cs', reasonKeys: ['auth-protocol-output'] },
  { file: 'src/Radish.Common/HttpContextTool/CurrentUser.cs', reasonKeys: ['identity-runtime'] },
  { file: 'frontend/radish.http/src/oidc-callback.ts', reasonKeys: ['official-consumer'] },
  { file: 'frontend/radish.console/src/api/moderationApi.ts', reasonKeys: ['external-long-id-contract'] },
  { file: 'clients/radish.flutter/lib/features/forum/data/forum_repository.dart', reasonKeys: ['external-long-id-contract'] },
  { file: 'scripts/check-long-id-safety.mjs', reasonKeys: ['default-flow-asset'] },
  { file: 'tests/Radish.Api.Tests/HttpTest/Radish.Api.AuthFlow.http', reasonKeys: ['official-consumer'] },
  { file: 'docs/guide/identity-claim-regression-playbook.md', reasonKeys: ['default-flow-asset'] },
  { file: '.github/workflows/repo-quality.yml', reasonKeys: ['default-flow-asset'] },
  { file: 'docs\\guide\\identity-claim-regression-playbook.md', reasonKeys: ['default-flow-asset'] },
];

const negativeCases = [
  'docs/changelog/2026-04/week1.md',
  'docs/planning/backlog.md',
  'docs/planning/current.md',
  'docs/guide/validation-baseline.md',
  'docs/guide/repo-quality-troubleshooting.md',
  '.github/rulesets/master-protection.json',
  '.github/PULL_REQUEST_TEMPLATE.md',
  'scripts/repo-quality-contract.mjs',
  'scripts/check-repo-quality-contract.mjs',
  'scripts/validate-ci.mjs',
  'frontend/radish.client/src/pages/Desktop/index.tsx',
  'frontend/radish.console/src/pages/Settings/Settings.tsx',
  'scripts/collect-changed-files.mjs',
  'README.md',
];

function main() {
  const positiveFiles = positiveCases.map((item) => item.file);
  const positiveMatches = new Set(collectIdentityImpactMatches(positiveFiles));
  const positiveDetails = new Map(
    collectIdentityImpactDetails(positiveFiles).map((detail) => [detail.file, detail])
  );
  const negativeMatches = collectIdentityImpactMatches(negativeCases);
  const reasonGroups = collectIdentityImpactReasonGroups(positiveFiles);
  const failures = [];

  for (const item of positiveCases) {
    const normalized = item.file.replace(/\\/g, '/');
    if (!positiveMatches.has(normalized)) {
      failures.push(`应命中但未命中：${normalized}`);
      continue;
    }

    const detail = positiveDetails.get(normalized);
    const actualReasonKeys = new Set(detail?.reasons.map((reason) => reason.key) ?? []);

    for (const reasonKey of item.reasonKeys) {
      if (!actualReasonKeys.has(reasonKey)) {
        failures.push(`命中原因缺失：${normalized} -> ${reasonKey}`);
      }
    }
  }

  for (const file of negativeMatches) {
    failures.push(`不应命中但被命中：${file}`);
  }

  console.log('[identity-impact-self-test]');
  console.log(`- 正样本：${positiveCases.length} 个`);
  console.log(`- 负样本：${negativeCases.length} 个`);
  console.log(`- 命中原因类别：${reasonGroups.length} 类`);

  if (failures.length === 0) {
    console.log('- 结果：身份语义影响面判定样本全部通过。');
    process.exit(0);
  }

  console.error(`- 结果：发现 ${failures.length} 条判定偏差。`);
  for (const failure of failures) {
    console.error(`  - ${failure}`);
  }

  process.exit(1);
}

main();
