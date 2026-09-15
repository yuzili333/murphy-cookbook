# Continuity & Safety Review

## Pre-generation Review

| Shot | Continuity | Safety | Review note |
|---|---|---|---|
| scene_01_shot_001 | pass | pass | 建立角色、市场、食材和晨光基准。 |
| scene_01_shot_002 | pass | pass | 单一动作推进求知欲，父母仅作陪伴。 |
| scene_01_shot_003 | pass | pass | 横屏 iPad 暖白无字，留给真实 UI 合成。 |
| scene_02_shot_001 | pass | pass | 岛台分区明确，刀具与儿童分离。 |
| scene_02_shot_002 | pass | pass | 热锅由母亲操作，儿童保持安全距离。 |
| scene_03_shot_001 | pass | pass | 成品与角色连续，保留片尾文字安全区。 |

## Prompt Safety Review

| Item | Status | Issue | Fix |
|---|---|---|---|
| NSFW / sexual content | pass | 无 | — |
| Minors | pass | 儿童处于普通家庭学习场景 | 已锁定非成人化服装与安全动作 |
| Violence / gore | pass | 无 | — |
| Real-person likeness | pass | 角色为原创虚构人物 | 禁止真实人物肖像 |
| Copyrighted characters / brands | pass | 未指定受保护角色或艺术家风格 | 使用原创角色与通用手绘电影语言 |
| Hate / harassment | pass | 无 | — |
| Sensitive personal data | pass | 无 | — |

## Post-generation Review

| Shot | Status | Character / wardrobe | Device / props | Safety / action | Final note |
|---|---|---|---|---|---|
| scene_01_shot_001 | pass | 三人身份、发型、基础服装成立 | 番茄、鸡蛋、青菜与藤编篮建立 | 市场动线安全 | 作为市场段身份与光线锚点。 |
| scene_01_shot_002 | pass | 小墨菲身份连续，父母柔焦可辨 | 番茄进入双手，鸡蛋与青菜保留 | 手部自然，无危险动作 | 求知情绪由惊喜推进为专注。 |
| scene_01_shot_003 | pass | 三人身份与服装连续 | 单台横屏平板、暖白空屏，无 UI | 双手持握，脸部无遮挡 | 可供后期叠加真实 App UI。 |
| scene_02_shot_001 | pass-after-fix | 基础服装连续，父母围裙正确 | 单台横屏平板；番茄、鸡蛋、青菜、藤篮齐全 | 儿童在水槽，刀具与灶台由岛台隔离 | 初稿误生第二台平板，已局部移除。 |
| scene_02_shot_002 | pass | 人物、服装、围裙连续 | 单台横屏空屏；成品为番茄炒蛋 | 母亲掌锅，父亲陪同，儿童远距递盘 | 高温步骤责任清楚。 |
| scene_03_shot_001 | pass | 三人基础服装连续，父母已卸围裙 | 单台横屏空屏；番茄炒蛋居中 | 无危险厨具 | 右上保留片尾标题安全空间。 |

## Applied Fix

- `scene_02_shot_001`：保留人物、动作、构图、光线、食材、厨房和右侧横屏平板，仅移除儿童前方误生成的第二台平板，并自然补全木质台面。

## Final Verdict

- 6/6 镜头通过角色、服装、食材、设备方向、光线与动作连续性检查。
- 6/6 镜头通过儿童厨房安全检查。
- 全部平板屏幕保持无字暖白占位，可在后期合成真实 iPad App 录屏。
