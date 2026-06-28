import SwiftUI

@available(iOS 18.0, macOS 15.0, *)
package struct DragCallbacks {
  let onDrag: (_ stackDrag: DragGesture.Value, _ scrollDrag: DragGesture.Value, _ externalDrag: DragGesture.Value) -> Void
  let onDrop: (_ stackDrag: DragGesture.Value, _ externalDrag: DragGesture.Value) -> Void

  let dragCoordinatesSpaceName: String
  let externalCoordinatesSpaceName: String
  let isEnabled: Bool
}

@available(iOS 18.0, macOS 15.0, *)
private struct DragCallbackKey: @preconcurrency EnvironmentKey {
  @MainActor static let defaultValue: DragCallbacks = .init(onDrag: { _, _, _ in }, onDrop: { _, _ in }, dragCoordinatesSpaceName: "", externalCoordinatesSpaceName: "", isEnabled: false)
}

@available(iOS 18.0, macOS 15.0, *)
extension EnvironmentValues {
  package var reorderableDragCallback: DragCallbacks {
        get { self[DragCallbackKey.self] }
        set { self[DragCallbackKey.self] = newValue }
    }
}

private struct HasDragHandlePreferenceKey: PreferenceKey {
  static var defaultValue: Bool { false }
  
  static func reduce(value: inout Bool, nextValue: () -> Bool) {
    value = value || nextValue()
  }
}

@available(iOS 18.0, macOS 15.0, *)
struct DragHandleViewModifier: ViewModifier {
  @Environment(\.reorderableDragCallback) private var dragCallbacks
  @State var alreadyHasDragHandle: Bool = false
  
  func body(content: Content) -> some View {
    content
      .onPreferenceChange(HasDragHandlePreferenceKey.self) { val in
        Task { @MainActor in
          alreadyHasDragHandle = val
        }
      }
      .gesture(
        SimultaneousGesture(
          SimultaneousGesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(dragCallbacks.dragCoordinatesSpaceName)),
            DragGesture(minimumDistance: 0, coordinateSpace: .named(scrollCoordinatesSpaceName))),
          DragGesture(minimumDistance: 0, coordinateSpace: .named(dragCallbacks.externalCoordinatesSpaceName)))
          .onChanged { values in
            guard let stackDrag = values.first?.first,
                  let scrollDrag = values.first?.second,
                  let externalDrag = values.second
            else { return }
            dragCallbacks.onDrag(stackDrag, scrollDrag, externalDrag)
          }
          .onEnded { values in
            guard let stackDrag = values.first?.first,
                  let scrollDrag = values.first?.second,
                  let externalDrag = values.second
            else { return }
            dragCallbacks.onDrag(stackDrag, scrollDrag, externalDrag)
            dragCallbacks.onDrop(stackDrag, externalDrag)
          },
        isEnabled: dragCallbacks.isEnabled && !alreadyHasDragHandle)
      .preference(key: HasDragHandlePreferenceKey.self, value: true)
  }
}

@available(iOS 18.0, macOS 15.0, *)
extension View {
  /// Makes this view the handle for dragging the element of the closest ``ReorderableVStack`` or ``ReorderableHStack``.
  ///
  /// Settings this on a subview of the element will make it the only way to move the element around.
  public func dragHandle() -> some View {
    modifier(DragHandleViewModifier())
  }
}
