import Foundation
import SodaCore
import Testing

@Suite("TaskToggler")
struct TaskTogglerTests {
    @Test("Toggles task checkboxes in place while preserving line endings and non-task lines")
    func togglesCheckboxesSafely() {
        let source = "# Todo\r\n- [ ] First\r\n  * [X] Nested\r\n> - [x] Quoted\r\n- Plain item\r\n"

        let step1 = TaskToggler.toggleCheckbox(in: source, atLine: 2)
        #expect(step1 == "# Todo\r\n- [x] First\r\n  * [X] Nested\r\n> - [x] Quoted\r\n- Plain item\r\n")

        let step2 = TaskToggler.toggleCheckbox(in: step1!, atLine: 3)
        #expect(step2 == "# Todo\r\n- [x] First\r\n  * [ ] Nested\r\n> - [x] Quoted\r\n- Plain item\r\n")

        let step3 = TaskToggler.toggleCheckbox(in: step2!, atLine: 4)
        #expect(step3 == "# Todo\r\n- [x] First\r\n  * [ ] Nested\r\n> - [ ] Quoted\r\n- Plain item\r\n")

        #expect(TaskToggler.toggleCheckbox(in: source, atLine: 5) == nil)
        #expect(TaskToggler.toggleCheckbox(in: source, atLine: 99) == nil)
        #expect(TaskToggler.toggleCheckbox(in: source, atLine: 0) == nil)
    }
}
