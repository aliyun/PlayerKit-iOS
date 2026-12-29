# **AI Education Scene Solution**

---

## **1. Scene Overview**

The **AI Education scene** is an integrated AI video solution built on AliPlayerKit and ApsaraVideo VOD, designed for **online education, professional training, and knowledge sharing**.

It uses the player as a unified entry point, with ApsaraVideo VOD providing video content and service support, combined with AI content understanding capabilities to automatically generate summaries, chapters, and knowledge points. Users can quickly grasp the content structure, locate key segments, and review at any time — transforming long videos from "watch start to finish" into "browse on demand, learn efficiently."

Whether for online courses, professional training, corporate learning, knowledge-based subscriptions, or academic lectures, this solution improves learning efficiency and viewing experience, revitalizes existing video content, and reduces the cost of integrating player and AI capabilities.

![AiEducation](../_media/ai_education/ai-education-ui-preview.png)

---

## **2. Core Capabilities**

The AI Education scene provides the following capabilities centered around "**quick understanding, precise navigation, and efficient review**":

| Capability | Description |
| ---------- | ----------- |
| Smart Chapters | Automatically identifies video content structure and generates chapters, displayed synchronously in the progress bar and chapter list; tap a chapter to jump to the corresponding segment |
| Content Summary | Provides video-level and chapter-level summaries, helping users quickly understand the main content and chapter key points |
| Knowledge Points | Automatically extracts key knowledge points from each chapter, displayed in a structured format for easy learning and review |
| Chapter Thumbnails | Displays representative frames for chapters, helping users quickly identify and locate target content |
| Orientation Adaptation | Automatically adjusts the interaction layout based on screen orientation: bottom panel in portrait, right-side panel in landscape |

---

## **3. Prerequisites**

Before integration, complete the following preparations:

| Item | Requirement |
| ---- | ----------- |
| Alibaba Cloud Services | [ApsaraVideo VOD](https://www.alibabacloud.com/en/product/apsaravideo-for-vod) and [Intelligent Media Services (IMS)](https://www.alibabacloud.com/en/product/ims) have been activated |
| Media Resources | Test videos prepared with AI content analysis completed |
| App Server | Deployed and able to provide play credentials and AI analysis data; refer to the open-source project [VodAppServer](https://github.com/MediaBox-Demos/VodAppServer) |

After completing the above, configure the App Server address and test video ID in `AiContentConstants` to start experiencing the AI Education scene.

---

## **4. Quick Start**

### **4.1 General Integration**

The AI Education scene is built on the PlayerKit scene layer. If you haven't completed the general integration steps, please refer to:

- [Integration Guide](../Integration-EN.md) — Scene layer integration (import `PlayerKit` and `SceneAiEducation` modules)
- [Quick Start](../QuickStart-EN.md) — Scene layer usage (launch scene pages)

After completing the general integration, only the following additional configuration is needed to experience the AI Education scene:

### **4.2 Configure App Server and Test Video**

Open `AiContentConstants.m` and modify the following configuration:

> 💡 You can use the official App Server address for a quick trial, but it is recommended to deploy your own server and use your own address. For deployment instructions, refer to [VodAppServer](https://github.com/MediaBox-Demos/VodAppServer).

```objc
NSString * const AiContentAppServerBaseURL = @"http://your-server-host:port";

NSString * const AiContentDefaultMediaId = @"your-media-id";
```

### **4.3 Verify Integration**

AI Education scene information:

| Item | Value |
|------|-------|
| ViewController | `SceneAiEducationViewController` |
| Schema | `playerkit://scenes/aieducation` |

After the page launches, the video starts playing as soon as the play credential is obtained. The chapter entry button appears only after the AI content (chapters / summary) is lazily loaded — tap it to view the chapter list and AI analysis content, confirming successful integration.

---

## **5. Architecture Overview**

The AI Education scene consists of the client, App Server, ICE/AI workflow, and VOD services.

The overall pipeline is divided into two phases:
- **Production Phase**: App Server triggers the AI analysis workflow; ICE fetches media assets and performs chapter extraction, summary generation, and knowledge point analysis, then writes structured results back to VOD.
- **Consumption Phase**: The client obtains play credentials and AI analysis results from App Server; PlayerKit handles video playback, chapter navigation, and AI content display.

### **5.1 Global Business Flow**

The global business flow describes the complete pipeline from AI analysis result production and storage to client consumption.

VOD is responsible for unified storage of media assets and AI analysis results; ICE/AI workflow handles content understanding and structured analysis; App Server encapsulates server-side capabilities and provides unified interfaces to the client.

![ProductArchitecture](../_media/ai_education/ProductArchitecture-EN.png)

### **5.2 Client Interaction Flow**

The client interaction flow describes the calling relationships between the client, PlayerKit, and App Server after the user enters the AI Education playback page.

During page initialization, the client first obtains the play credential and starts playback immediately, then lazily loads the AI analysis results. Once ready, the results are written to `AliPlayerController.chapters`, the controller broadcasts `playerDidUpdateChapters`, and the chapter UI appears automatically. Users can then view chapters, summaries, and knowledge points through the chapter content panel and jump to corresponding video positions.

![CallSequence](../_media/ai_education/CallSequence-EN.png)

When the AI analysis request fails or returns empty results, playback still works normally without displaying the chapter and AI analysis panel.

### **5.3 Client Layered Architecture**

The client adopts a layered design with the Scene layer, PlayerKit capability layer, and Player SDK.

The Scene layer handles page orchestration, data loading, and AI content display; PlayerKit provides player control bar entry and panel extension capabilities through the Slot mechanism; the underlying Player SDK handles media playback, progress control, and playback state callbacks.

![LayeredArchitecture](../_media/ai_education/LayeredArchitecture-iOS-EN.png)

---

## **6. Server-Side APIs**

### **6.1 Get Play Credentials**

```
GET {AppServerBaseURL}/appServer/GetVideoPlayAuth?videoId={vid}
```

**Request Parameters**:

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `videoId` | String | Yes | Video ID |

**Response Example**:

```json
{
  "code": 0,
  "success": true,
  "data": {
    "videoId": "your-video-id",
    "playAuth": "eyJ..."
  }
}
```

**Response Field Description**:

| Field | Type | Description |
|-------|------|-------------|
| `code` | Integer | Business return code, 0 indicates success |
| `success` | Boolean | Whether the request succeeded |
| `data.videoId` | String | Video ID |
| `data.playAuth` | String | Base64-encoded play authorization credential (time-limited) |

### **6.2 Get AI Analysis Content**

```
GET {AppServerBaseURL}/GetMediaAiAnalysisByResultType?MediaId={vid}
```

**Request Parameters**:

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `MediaId` | String | Yes | Media ID |
| `ResultType` | String | No | Result type: `Chapter` or `Summary`; returns all types if omitted |

**Response Example**:

```json
{
  "AiAnalysisResult": [
    {
      "ResultType": "Chapter",
      "Title": "Video Title",
      "Extra": "{\"Summary\":\"Fallback summary text\"}",
      "ChapterContentItems": [
        {
          "ChapterId": "1",
          "StartTime": 0,
          "EndTime": 120000,
          "ChapterTitle": "Course Overview",
          "Summary": "This chapter introduces the overall course content...",
          "ThumbnailUrl": "https://example.com/thumb1.jpg",
          "KnowledgePoints": [
            {
              "PointId": "1",
              "Point": "Core Concept",
              "PointDescription": "Detailed description of the core concept..."
            }
          ]
        }
      ]
    },
    {
      "ResultType": "Summary",
      "Title": "Video Title",
      "SummaryContent": {
        "ParagraphSummary": "Overall video content summary...",
        "MarkdownContent": "# Chapter Title\nDetailed content...",
        "MindMapSummary": [
          {
            "Title": "Topic Branch",
            "Topic": ["Sub-topic A", "Sub-topic B"]
          }
        ]
      },
      "Tags": ["Education", "Technology"]
    }
  ]
}
```

> 💡 To integrate with your own server, simply return the same JSON structure. The client does not depend on the server-side implementation.

**Chapter Field Description**:

| Field | Type | Description |
|-------|------|-------------|
| `ChapterId` | String | Unique chapter identifier |
| `StartTime` | Integer | Chapter start time (milliseconds) |
| `EndTime` | Integer | Chapter end time (milliseconds) |
| `ChapterTitle` | String | Chapter title |
| `Summary` | String | Chapter summary |
| `ThumbnailUrl` | String | Chapter thumbnail URL |
| `KnowledgePoints` | Array | Knowledge point list |
| `KnowledgePoints[].PointId` | String | Knowledge point ID |
| `KnowledgePoints[].Point` | String | Knowledge point name |
| `KnowledgePoints[].PointDescription` | String | Knowledge point description |

**Summary Field Description**:

| Field | Type | Description |
|-------|------|-------------|
| `SummaryContent.ParagraphSummary` | String | Overall video paragraph summary |
| `SummaryContent.MarkdownContent` | String | Complete analysis content in Markdown format |
| `SummaryContent.MindMapSummary` | Array | Mind map branch list, each item contains Title(String) and Topic(Array\<String\>) |
| `Tags` | Array\<String\> | Video tag list |

---

## **7. Data Models and Mapping**

### **7.1 Data Mapping**

Server JSON is directly mapped into DTOs by `AiAnalysisResponse`, then assembled into business models by `AiContentAssembler`. The following shows the mapping from server-side fields to client DTOs and business models:

| Server JSON Field | Client DTO | Business Model | Description |
|-----------------|-----------|---------|------|
| `ChapterId` | `ChapterContentItem.chapterId` | `ChapterInfo.chapterId` | Chapter ID |
| `StartTime` | `ChapterContentItem.startTime` | `ChapterInfo.startMs` | Milliseconds |
| `EndTime` | `ChapterContentItem.endTime` | `ChapterInfo.endMs` | Milliseconds |
| `ChapterTitle` | `ChapterContentItem.chapterTitle` | `ChapterInfo.title` | Chapter title |
| `ThumbnailUrl` | `ChapterContentItem.thumbnailUrl` | `ChapterInfo.thumbnailUrl` | Thumbnail |
| `Summary` | `ChapterContentItem.summary` | — | Chapter summary (retained in DTO, not mapped to a business model) |
| `KnowledgePoints[]` | `ChapterContentItem.knowledgePoints` | — | Knowledge point list (retained in DTO, not mapped to a business model) |
| `ParagraphSummary` | `SummaryContent.paragraphSummary` | `SummaryInfo.paragraphSummary` | Video-level summary |
| `MarkdownContent` | `SummaryContent.markdownContent` | `SummaryInfo.markdownContent` | Complete Markdown analysis content |
| `MindMapSummary[]` | `SummaryContent.mindMapSummary` | `SummaryInfo.mindMapItems` | Preserves complete MindMapItem structure (with title and topics) |

### **7.2 Aggregated Model**

The final aggregation is `AiAnalysisResponse`, containing:

| Field | Type | Description |
|-------|------|-------------|
| `mediaId` | `NSString *` | Media ID |
| `aiAnalysisResult` | `NSArray<ResultItem *> *` | AI analysis result list |
| `chapterResult` | `ResultItem *` | Chapter-type result item (convenience lookup; traverses to match the Chapter type) |
| `summaryResult` | `ResultItem *` | Summary-type result item (convenience lookup; traverses to match the Summary type) |

**DTO Model Details**:

- `SummaryContent` contains three properties: `paragraphSummary` (NSString, paragraph summary), `markdownContent` (NSString, complete Markdown analysis), `mindMapSummary` (`NSArray<MindMapItem *>`, mind map branch list)
- `MindMapItem` model: `title` (NSString, mind map node title), `topics` (NSArray\<NSString *\>, sub-topic list)

The panel display style is determined by the actual data present in `AiAnalysisResponse`, with each TAB mapping one-to-one to a result item:

| Condition | Rendering Mode |
|-----------|----------------|
| Only `chapterResult` is non-empty | Shows the Chapter TAB only, rendering the `chapters` list |
| Only `summaryResult` is non-empty | Shows the AI Analysis TAB only, rendering `summary`'s overall summary + tags + Markdown |
| Both are non-empty | Shows dual TABs: Chapter TAB renders `chapters`, AI Analysis TAB renders `summary` |

### **7.3 Client Data Architecture**

The refactored client data architecture adopts a layered design, separating data assembly from UI rendering responsibilities.

**Data Flow**:

```
Server JSON → AiAnalysisResponse (DTO) → AiContentAssembler → AiContentViewModel → ChapterContentView (UI)
```

**Client Model Reference**:

| Class | Responsibility | Key Properties |
|-------|----------------|----------------|
| `AiContentAssembler` | Data assembly: converts DTO to ViewModel | `+buildViewModelFromResponse:` |
| `AiContentViewModel` | UI view model, sole data entry for the panel | `chapters`, `knowledgeItems`, `summaryInfo`, `hasChapterData`, `hasSummaryData` |
| `KnowledgeInfo` | TextAnalysis chapter display model | `title`, `startMs`, `endMs`, `contentMarkdown` (pre-formatted: `- **Point**：Description`) |
| `SummaryInfo` | GraphicAnalysis summary display model | `paragraphSummary`, `mindMapItems`, `markdownContent` |

**Design Principles**:

- `AiAnalysisResponse` maintains a pure DTO role, directly mapping server JSON
- `AiContentAssembler` handles all data assembly responsibilities (formatting, extraction, transformation)
- `ChapterContentView` initializes via `initWithViewModel:`, performing pure rendering without any data processing
- Knowledge point rendering format is pre-assembled by the Assembler: `- **{Point}**：{Description}` (Chinese colon)

**TAB Combination Rules** (determined by ViewModel's `hasChapterData` / `hasSummaryData`):

| Condition | Rendering Mode |
|-----------|----------------|
| Only `hasChapterData` | Dual TABs: ChaptersOnly (Chapters) + TextAnalysis (AI Analysis) |
| Only `hasSummaryData` | No TABs: GraphicAnalysis (AI Analysis) |
| Both present | Dual TABs: ChaptersOnly (Chapters) + GraphicAnalysis (AI Analysis) |

---

## **8. Customization and Extension**

### **8.1 Replacing the Data Source**

The built-in `SceneAiEducationViewController` loads data internally through `AiContentLoader`. To use your own data source, refer to the ViewController's implementation flow and replace the data loading logic:

```objc
// Custom loading example
AiContentLoader *loader = [[AiContentLoader alloc] initWithBaseURL:@"http://your-server"];
[loader loadPlayAuthWithVideoId:@"your-vid"
                     completion:^(NSString * _Nullable playAuth) {
    // Start playback as soon as playAuth is available; AI content loads afterwards...
}];
[loader loadAiAnalysisWithMediaId:@"your-vid"
                       completion:^(AiAnalysisResponse * _Nullable response) {
    // Write chapters once AI content is ready; chapter UI refreshes on broadcast...
    playerController.chapters = [AiContentAssembler buildChaptersFromResponse:response];
}];
```

### **8.2 Customizing the UI**

- Replace chapter content panel style: Subclass `ChapterContentView` for custom layout
- Extend Slots: Register custom slots via `SlotManager`
- See [Slot System](../advanced/SlotSystem-EN.md) for details

### **8.3 Integrating into an Existing ViewController**

If you prefer not to use the built-in `SceneAiEducationViewController`, refer to its implementation:

1. Initialize `AliPlayerView` and `AliPlayerController`
2. Set `AliPlayerModel`'s `sceneType` to `SceneTypeAIVod`
3. Load the play credential and start playback
4. Register the `ChapterButtonSlot` custom slot
5. Write `AliPlayerController.chapters` once AI content is ready (lazy loading)

```objc
// 1. Create player components
AliPlayerView *playerView = [[AliPlayerView alloc] initWithFrame:self.view.bounds];
[self.view addSubview:playerView];

AliPlayerController *playerController = [[AliPlayerController alloc] init];

// 2. Configure video source (VidAuth method); chapter data may not be ready yet
VideoSource *source = [VideoSource vidAuthSourceWithVid:mediaId playAuth:playAuth];
AliPlayerModel *model = [[AliPlayerModel alloc] initWithVideoSource:source];
model.sceneType = SceneTypeAIVod;

// 3. Register chapter button custom slot
CustomSlotType *slotType = [CustomSlotType typeWithKey:@"chapter_button" order:85];
[playerView.slotManager registerCustomSlotType:slotType
                                      provider:^UIView<SlotProtocol> *(UIView *parentView) {
    return [[ChapterButtonSlot alloc] initWithFrame:parentView.bounds];
}];

// 4. Configure and attach (playback starts automatically after attach)
[playerController configure:model];
[playerView attach:playerController];

// 5. Write chapters once AI content is ready: the runtime write broadcasts
//    playerDidUpdateChapters, so markers, chips and the chapter panel refresh automatically
playerController.chapters = [AiContentAssembler buildChaptersFromResponse:response];
```

---

## **9. Integration FAQ**

| Problem | Solution |
|---------|----------|
| Play credential fetch failed | Check that the App Server address is correct, network is connected, and VideoId is valid |
| AI content is empty | Confirm that AI analysis is enabled for the video; the client degrades to normal playback mode (no AI panel) |
| How to use my own video ID | Modify `AiContentDefaultMediaId` in `AiContentConstants.m` |
| Panel anomaly on orientation change | The panel uses `FullscreenTransition.isInFullscreen` to determine current state; ensure the ViewController supports multiple orientations |
| How to disable a specific AI capability | Simply don't return the corresponding ResultType from the server-side API |
| SDK version compatibility | Requires Alibaba Cloud Player SDK ≥ 7.16.0 |
| Markdown rendering issues | Confirm the vendored `ThirdParty/AntMarkdown` source is intact and referenced via `:path` in the Podfile |
| Chapter button appears late | Chapters support lazy loading: AI content is still loading after playback starts, and the button shows only after it is written to `AliPlayerController.chapters`; confirm the `AiAnalysisResponse` contains chapter / summary results |
| Chapter UI not refreshed after data update | Mutating `ChapterInfo` properties does not trigger a broadcast; reassign `AliPlayerController.chapters` instead |
| Network timeout | `AiContentLoader` has a 5-second timeout for both connection and reading; customize by creating your own Loader |
