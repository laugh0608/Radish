---
maintenance: living
layout: home
title: Radish 文档
titleTemplate: 兴趣社区与知识沉淀
hero:
  name: Radish
  text: 面向真实互动与持续复访的现代社区
  tagline: 以帖子、评论和问答为内容核心，以聊天、关注、通知与 Docs 形成复访和知识沉淀
  actions:
    - theme: brand
      text: 开发快速上手
      link: /guide/getting-started
    - theme: alt
      text: 当前进行中
      link: /planning/current
    - theme: alt
      text: 开发指南
      link: /guide/
features:
  - icon: 💬
    title: 社区内容主轴
    details: 帖子、评论和问答承载内容生产与讨论，不以功能目录或激励系统替代社区价值。
  - icon: 🔁
    title: 参与与复访闭环
    details: 聊天、关注和通知连接发现、参与、关系与再次访问，Docs 负责沉淀长期可读知识。
  - icon: 🌐
    title: Web-first 正式产品
    details: Web 覆盖 PC / mobile 浏览器；Flutter Native 次级覆盖原生 PC / mobile 安装包，WebOS 只保留历史兼容，Tauri 已弃用。
  - icon: 🧱
    title: 可持续工程治理
    details: 分层架构、统一契约、风险分级验证和有限阶段门禁共同支撑长期维护。
---

# Radish 文档

Radish 是面向真实互动与持续复访的兴趣社区。帖子、评论和问答承载讨论，关注、聊天和通知连接参与者，Docs 沉淀可持续维护的知识。

## 快速入口

- **正式发布**　[Web v27.1.1-release](https://github.com/RadishIntelligence/Radish/releases/tag/v27.1.1-release) · [验收、镜像摘要与升级说明](records/m15-release-record-v27.1.1-2027-01-01.md)
- **开发第一天**　[快速开始](guide/getting-started.md) → [架构总览](architecture/overview.md) → [开发规范](architecture/specifications.md) → [指南索引](guide/index.md)
- **接手任务**　[当前进行中](planning/current.md) → [能力专题地图](planning/topics.md) → 对应子专题 → [验证基线](guide/validation-baseline.md)与[验收记录](records/index.md)
- **了解产品**　[整体路线图](development-plan.md) · [前端设计](frontend/design.md) · [客户端连接](frontend/client-server-connection-plan.md) · [用户承诺](guide/user-commitments.md)
- **运行实例**　[运行与排障](guide/operations-runbook.md) · [配置](guide/configuration.md) · [部署](deployment/guide.md) · [生产迁移](guide/production-database-migration-deployment.md)

## 当前协作

- [Agent 协作](guide/agent-collaboration.md) · [文档标准](STANDARDS.md) · [分支与 PR](adr/0001-branch-and-pr-governance.md) · [页面联调](guide/browser-smoke.md)
- [发布后维护与功能完成](planning/post-release-maintenance-feature-completion.md) · [组织迁移与交付](planning/organization-transfer.md) · [后置事项](planning/backlog.md) · [工程改进](planning/engineering-improvement-candidates.md)

## 历史与证据

[阶段归档](planning/archive.md)收录早期计划与 P3-12 候选材料。[开发日志](changelog/index.md)按月查阅，后续专题和发布结果从[记录索引](records/index.md)进入。
