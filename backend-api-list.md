# Murphy's Cookbook 后端接口清单

## Murphy 3.0 对话接口

生产环境在下列路径前加 `/murphy`。服务端按请求处理，设备负责会话、草稿、附件、记忆与购物清单的存储和删除。

- `POST /api/v1/chat/stream` 接收 JSON。必填 `message` 为 1 至 2000 个字符。`locale` 为 `en` 或 `zh`。可传 `history`（最多 20 条 `role` 和 `text`）、`recipes`（最近三道菜，原顺序）、`ingredients`（最多 30 种）、`favorites`、`memory`、`allergens`。数量与菜名用于追问。明确排除项单独传递。
- 支持内置菜谱的客户端传 `catalogVersion: "phone-v1"`。服务端把 30 道菜的双语名称、食材用量、忌口、工具、时长和步骤摘要等元数据加入模型上下文，不传图片。目录独立于最近三道菜。匹配卡片的 ID 为 `murphy.<资源名>`，客户端按 ID 恢复本地原菜谱并复核忌口。改配方或无匹配时使用独立的 `recipe_gen_` 卡片。未传版本或版本不一致时沿用生成流程。
- SSE 按顺序发送 `status`、`text-delta` 和可选 `card`。`recipe-card` 的 `props.data.recipes` 是已校验卡片的完整快照，客户端按事件 ID 替换。`kitchen-action` 的 `props.data` 含 `action` 和从 1 开始的 `index`（save、shopping、cook）或 `value`（remember）。收到建议时不改变本地数据，用户点击确认后再执行。错误用 `error` 事件，流以 `finish` 结束。中止请求可取消生成。
- Chat、做法和烹饪追问流中的 `status` 可在正文前后多次到达，包含 `code`、本地化的 `message` 和自本次处理开始的 `elapsedMs`。例如 `catalog` 表示已载入目录，`composing` 表示已收到模型首段输出，`retry` 表示新一次尝试已开始，`matched` 和 `step` 只在校验相应内容后发送。客户端以 `finish` 结束等待，出现 `error` 后的 `finish` 只表示关闭流。旧版仅带 `message` 的状态仍可识别。
- SSE 每 8 秒发送注释 `: keep-alive`。客户端忽略注释，不把状态放入聊天正文、朗读内容或下一轮模型上下文。进度只记录业务事件，不包含原始模型片段。图片识别和语音转写仍为单次响应。
- 客户端传入 `supportsServingCards: true` 且上下文只有一道菜时，调整份数可返回 `serving-change` 卡片，`props.data.servings` 是 1 到 12 的整数。客户端保留原菜谱和原用量，按目标份数换算。未声明支持的客户端沿用菜谱卡片。Chat 的 SSE 错误码 `MODEL_TIMEOUT` 表示模型超时，`GENERATION_FAILED` 表示生成或校验失败。
- `POST /api/v1/chat/speech` 接收 `{"text":"洗净浆果。","locale":"zh"}`，支持 `zh` 和 `en`，文本去空白后 1 至 1000 个 UTF-16 码元。仅将待朗读文本随固定童声指令发送到 SiliconFlow CosyVoice2，返回不缓存的 `audio/mpeg`。客户端在离线或合成失败时改用设备语音，用户停止或切换步骤时取消当前朗读。
- `POST /api/v1/chat/transcribe` 接收 multipart 的 `audio`（单声道 16 kHz 16 位 PCM WAV，最长 60 秒）、可选 `locale` 和 `durationMs`，返回 `{"data":{"text":"…"}}`。客户端允许回放、重录和编辑文字。
- 一次最多选五张照片。客户端去除元数据，每张单独调用 `POST /api/v1/ingredients/recognize-image`。无置信度或低于 0.7 时确认后再用，空结果允许重试。对话请求只发送合并食材和转写文字。点击菜谱才请求 `POST /api/v1/recipes/detail/stream`。

## 1. 文档目的
本文档定义 Murphy's Cookbook MVP 阶段所需的核心后端接口、请求响应结构和关键业务规则，供服务端开发和前后端联调使用。

## 2. 接口设计原则
1. 围绕 MVP 闭环设计，不做超前扩展。
2. 所有推荐逻辑必须包含年龄、过敏原、口味偏好、饮食习惯。
3. 所有安全提示必须结构化返回。
4. 所有异常场景必须可识别、可兜底。

## 3. 核心数据对象

### 3.1 ChildProfile
- `id`
- `nickname`
- `age`
- `tastePreferences`
- `allergens`
- `dietaryHabits`
- `updatedAt`

### 3.2 Ingredient
- `id`
- `name`
- `normalizedName`
- `quantity`
- `source`
- `confidence`

### 3.3 RecipeRecommendation
- `id`
- `name`
- `ageRange`
- `difficulty`
- `estimatedTimeMinutes`
- `fitReasons`
- `riskAlerts`
- `nutritionSummary`
- `canCookWithCurrentIngredients`

### 3.4 RecipeDetail
- `id`
- `name`
- `heroImage`
- `ageRange`
- `difficulty`
- `prepTimeMinutes`
- `cookTimeMinutes`
- `ingredients`
- `steps`
- `nutrition`
- `safetyAlerts`

## 4. 接口列表

### 4.1 创建儿童档案
- `POST /api/v1/child-profiles`

请求体：
```json
{
  "nickname": "Murphy",
  "age": 8,
  "tastePreferences": ["light", "sweet-corn-like"],
  "allergens": ["peanut"],
  "dietaryHabits": ["low-salt"]
}
```

响应体：
```json
{
  "data": {
    "id": "cp_001",
    "nickname": "Murphy",
    "age": 8,
    "tastePreferences": ["light", "sweet-corn-like"],
    "allergens": ["peanut"],
    "dietaryHabits": ["low-salt"],
    "updatedAt": "2026-04-23T09:00:00Z"
  }
}
```

### 4.2 查询儿童档案列表
- `GET /api/v1/child-profiles`

### 4.3 更新儿童档案
- `PATCH /api/v1/child-profiles/:profileId`

### 4.4 上传食材图片并识别
- `POST /api/v1/ingredients/recognize-image`

请求体：
- `multipart/form-data`
- 字段：`image`

响应体：
```json
{
  "data": {
    "ingredients": [
      {
        "id": "ing_001",
        "name": "西红柿",
        "normalizedName": "番茄",
        "quantity": null,
        "source": "image",
        "confidence": 0.93
      }
    ]
  }
}
```

### 4.5 语音食材转写与解析
- `POST /api/v1/ingredients/parse-voice`

请求体：
```json
{
  "audioUrl": "https://example.com/audio.wav"
}
```

### 4.6 文本食材解析
- `POST /api/v1/ingredients/parse-text`

请求体：
```json
{
  "text": "两个鸡蛋，一个番茄，半根黄瓜"
}
```

### 4.7 提交确认后的食材并获取推荐
- `POST /api/v1/recommendations/recipes`

请求体：
```json
{
  "profileId": "cp_001",
  "ingredients": [
    {
      "name": "番茄",
      "normalizedName": "番茄",
      "quantity": "1个",
      "source": "manual"
    },
    {
      "name": "鸡蛋",
      "normalizedName": "鸡蛋",
      "quantity": "2个",
      "source": "voice"
    }
  ],
  "sortBy": "balanced",
  "allowExtraIngredients": true
}
```

响应体：
```json
{
  "data": {
    "recipes": [
      {
        "id": "recipe_001",
        "name": "番茄鸡蛋面",
        "englishName": "Tomato Egg Noodles",
        "nameLearning": {
          "characters": [
            {
              "character": "番",
              "pinyin": "fān",
              "strokes": 12,
              "structure": "上下结构",
              "hint": "上面像采字头，下面是田。"
            }
          ]
        },
        "ageRange": "7-12",
        "difficulty": "easy",
        "estimatedTimeMinutes": 20,
        "fitReasons": ["使用现有食材", "口味清淡", "适合 8 岁儿童参与"],
        "riskAlerts": ["煮面和开火步骤需要家长陪同"],
        "nutritionSummary": "含蛋白质和碳水，适合作为一餐主食",
        "canCookWithCurrentIngredients": true
      }
    ],
    "filteredAllergens": [],
    "sortBy": "balanced"
  }
}
```

业务规则：
- `profileId` 必填
- 必须基于档案中的过敏原进行过滤
- 若无完全匹配菜谱，可返回“补充少量食材后可制作”的结果

### 4.8 查询菜谱详情
- `GET /api/v1/recipes/:recipeId`

响应体：
```json
{
  "data": {
    "id": "recipe_001",
    "name": "番茄鸡蛋面",
    "englishName": "Tomato Egg Noodles",
    "nameLearning": {
      "characters": [
        {
          "character": "番",
          "pinyin": "fān",
          "strokes": 12,
          "structure": "上下结构",
          "hint": "上面像采字头，下面是田。"
        }
      ]
    },
    "heroImage": "/mock/recipe-tomato-egg-noodle.png",
    "ageRange": "7-12",
    "difficulty": "easy",
    "prepTimeMinutes": 5,
    "cookTimeMinutes": 15,
    "ingredients": [
      {
        "name": "番茄",
        "quantity": "1个"
      }
    ],
    "steps": [
      {
        "id": "step_1",
        "title": "切番茄",
        "description": "把番茄切成小块",
        "riskLevel": "medium",
        "requiresParentAssist": true,
        "tip": "切的时候慢一点，手指要离刀远一点"
      }
    ],
    "nutrition": {
      "summary": "适合儿童的一餐主食"
    },
    "safetyAlerts": ["刀具步骤需要家长陪同"]
  }
}
```

### 4.9 提交成果并生成点评
- `POST /api/v1/cooking-feedback`

请求体：
```json
{
  "profileId": "cp_001",
  "recipeId": "recipe_001",
  "imageUrl": "https://example.com/result.jpg",
  "tasteFeedback": "很好吃",
  "difficultyFeedback": "煮面的时候有点难"
}
```

响应体：
```json
{
  "data": {
    "praise": "颜色搭配很棒，看起来很有食欲",
    "improvement": "下次可以把番茄切得更均匀一些",
    "nextSuggestion": "你可以尝试做另一道类似的鸡蛋料理"
  }
}
```

### 4.10 查询最近烹饪记录
- `GET /api/v1/history/recent-cooked`

## 5. 错误码建议
- `INVALID_ARGUMENT`
- `PROFILE_NOT_FOUND`
- `INGREDIENT_PARSE_FAILED`
- `IMAGE_RECOGNITION_FAILED`
- `NO_RECIPE_MATCHED`
- `RECIPE_NOT_FOUND`
- `FEEDBACK_GENERATION_FAILED`

## 6. 典型异常场景
1. 图片上传成功但未识别到有效食材。
2. 语音转写失败或内容不完整。
3. 用户档案缺少过敏原信息。
4. 食材与饮食限制冲突导致无推荐结果。
5. 菜谱详情存在高风险步骤，需要前端显著展示。

## 7. 联调建议
- 第一阶段以 mock API 固定返回结构联调前端。
- 第二阶段替换识别和推荐接口的内部实现，但尽量不变更外层返回结构。
