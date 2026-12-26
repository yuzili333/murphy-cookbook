import MurphyCore
import SwiftUI

struct RootGateView: View {
  let model: AppModel
  @AppStorage("murphy.onboarding-complete") private var completedOnboarding = false
  @State private var isShowingTestOnboarding = ProcessInfo.processInfo.arguments.contains(
    "-ui-testing-show-onboarding")

  var body: some View {
    if UIDevice.current.userInterfaceIdiom == .phone {
      if model.isBootstrapped {
        PhoneRoot(model: model)
      } else {
        ProgressView("Preparing the kitchen…")
      }
    } else {
      tablet
    }
  }

  private var tablet: some View {
    Group {
      if completedOnboarding && !isShowingTestOnboarding {
        if model.isBootstrapped {
          AgentRootView(model: model)
        } else {
          ProgressView(model.text("正在准备厨房…", "Preparing the kitchen…"))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      } else {
        OnboardingView(model: model) {
          completedOnboarding = true
          isShowingTestOnboarding = false
        }
      }
    }
    .background(StorybookBackdrop())
    .tint(MurphyTheme.primary)
  }
}

struct AgentRootView: View {
  @Bindable var model: AppModel
  @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly

  var body: some View {
    NavigationSplitView(columnVisibility: $columnVisibility) {
      SidebarView(model: model, onSelection: closeSidebar)
        .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 360)
    } detail: {
      ResponsiveAgentChatContainer(model: model)
        .toolbar { navigationToolbar }
    }
    .toolbar(removing: .sidebarToggle)
    .navigationSplitViewStyle(.balanced)
    .background(StorybookBackdrop())
    .tint(MurphyTheme.primary)
    .sheet(item: $model.presentedSheet) { destination in
      switch destination {
      case .settings:
        SettingsView(model: model)
          .presentationSizing(.form)
      case .camera:
        CameraPicker { data in
          model.presentedSheet = nil
          Task { await model.recognizeImage(data: data) }
        }
        .ignoresSafeArea()
      case .ingredientKnowledge(let ingredient):
        IngredientKnowledgeView(model: model, ingredient: ingredient)
          .presentationSizing(.form)
      case .nameLearning(let recipeID):
        if let recipe = findRecipe(recipeID) {
          NavigationStack { NameLearningView(model: model, recipe: recipe) }
        }
      case .video(let recipeID):
        if let video = model.recipeVideos[recipeID] {
          NavigationStack { RecipeVideoView(model: model, video: video) }
            .presentationSizing(.page)
            .presentationBackground(MurphyTheme.background)
        }
      }
    }
    .alert(
      model.text("出了点小状况", "Something went wrong"),
      isPresented: Binding(
        get: { model.errorMessage != nil },
        set: { if !$0 { model.errorMessage = nil } }
      )
    ) {
      Button(model.text("知道了", "OK"), role: .cancel) { model.errorMessage = nil }
    } message: {
      Text(model.errorMessage ?? "")
    }
  }

  @ToolbarContentBuilder
  private var navigationToolbar: some ToolbarContent {
    ToolbarItemGroup(placement: .topBarTrailing) {
      Button(action: showSettings) {
        Image(systemName: "gearshape")
          .frame(minWidth: 44, minHeight: 44)
      }
      .accessibilityLabel(model.text("设置", "Settings"))
      .accessibilityIdentifier("open-settings")
      .help(model.text("设置", "Settings"))

      Button(action: createConversation) {
        Image(systemName: "square.and.pencil")
          .frame(minWidth: 44, minHeight: 44)
      }
      .buttonStyle(.borderedProminent)
      .buttonBorderShape(.circle)
      .accessibilityLabel(model.text("新建对话", "New conversation"))
      .accessibilityIdentifier("new-conversation")
      .help(model.text("新建对话", "New conversation"))
    }
  }

  private func closeSidebar() {
    withAnimation(.snappy) { columnVisibility = .detailOnly }
  }

  private func showSettings() {
    model.presentedSheet = .settings
  }

  private func createConversation() {
    model.createConversation()
    closeSidebar()
  }

  private func findRecipe(_ id: String) -> RecipeSummary? {
    model.sessions.flatMap(\.messages).flatMap(\.recipes).first { $0.id == id }
      ?? model.favorites.first { $0.id == id }?.recipe
  }
}

private struct ResponsiveAgentChatContainer: View {
  let model: AppModel

  var body: some View {
    GeometryReader { proxy in
      AgentChatView(
        model: model,
        layoutMode: MurphyLayoutMode(containerSize: proxy.size)
      )
    }
  }
}
