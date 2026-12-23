import SwiftUI

struct K8sSettings: View {

    @AppStorage("k8sNamespace") private var namespace: String = "default"
    @AppStorage("k8sContext") private var context: String = ""

    var body: some View {
        Form {
            Section("Cluster") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Context")
                        .font(.callout)
                    TextField("Leave empty for current context", text: $context)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Namespace")
                        .font(.callout)
                    TextField("default", text: $namespace)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                }
            }
        }
        .formStyle(.grouped)
    }
}
