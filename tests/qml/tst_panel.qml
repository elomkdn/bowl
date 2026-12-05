import QtQuick
import QtTest
import org.kde.plasma.components as PC3
import "../../package/contents/ui" as Widget
import "../../package/contents/ui/Accounts.js" as Accounts
TestCase {
    name: "BowlPanel"
    visible: true
    width: 400
    height: 500
    when: windowShown
    function i18n(s) { return s }
    function i18nc(c,s) { return s }
    QtObject {
        id: fixture
        property var agents: ({claude: {installed:true,accounts:[{id:"default",label:"Personal",windows:[]},{id:"123",label:"Work",windows:[]},{id:"456",label:"Pending",pending:true,windows:[]}]}, opencode: {providers:{openai:{tokens:4,cost:0.1}}}})
        property var installedAgents: ["claude"]
        property var agentNames: ({claude:"Claude",codex:"Codex",opencode:"OpenCode"})
        property string agent: "claude"
        property var projects: []
        property var windows: []
        property var days: [0,0,0,0,0,0,0]
        property var current: ({})
        property var mainWindow: null
        property bool hasQuota: false
        property bool limited: false
        property double usedMain: 0
        property string launchError: ""
        property string accountError: ""
        property bool accountBusy: false
        property bool refreshing: false
        readonly property string agentName: agentNames[agent]
        function setAgent(id) { agent=id }
        property string selected: "default"
        property string action: ""
        function selectedAccount(p) { return {id:selected} }
        function selectAccount(p,id) { selected=id }
        function autoSwitch(p) { return false }
        function setAutoSwitch(p,on) {}
        function manageAccount(act,p,id,name) { action=act+" "+p+" "+id }
    }
    Widget.PopupView { id: panel; app: fixture; width: 360; height: implicitHeight }
    function withText(root, text) {
        if (root.text === text && root.visible) return root
        for (const child of root.children || []) {
            const found=withText(child,text)
            if (found) return found
        }
        return null
    }
    function test_agentNavigation() {
        fixture.installedAgents = ["codex", "opencode"]
        fixture.agent = "codex"
        tryVerify(() => withText(panel, "OpenCode") !== null)
        withText(panel, "OpenCode").click()
        compare(fixture.agent, "opencode")
        withText(panel, "Subscriptions").click()
        verify(panel.showingSubscriptions)
        verify(!withText(panel, "OpenCode").checked)
        withText(panel, "OpenCode").click()
        verify(!panel.showingSubscriptions)
        verify(withText(panel, "OpenCode").checked)
        fixture.installedAgents = ["claude"]
        fixture.agent = "claude"
    }
    function test_plasmoidEntryPoint() {
        const component = Qt.createComponent("../../package/contents/ui/main.qml")
        compare(component.status, Component.Ready, component.errorString())
    }
    function test_switchOnlyToFreshAvailableQuota() {
        const now = 5000
        const row = (id, used, at) => ({id: id, updatedAt: at, windows: [{resetsAt: 6000, utilization: used}]})
        const active = row("default", 0.95, now)
        const next = row("work", 0.51, now)
        const stale = row("old", 0.1, now - 1201)
        const expired = row("reset", 0.1, now)
        expired.windows[0].resetsAt = now
        const exhausted = row("week", 0.1, now)
        exhausted.windows.push({resetsAt: 8000, utilization: 1})
        const accounts = [active, stale, expired, exhausted, next]
        compare(Accounts.nextAccount(accounts, active, now).id, "work")
        compare(Accounts.nextAccount(accounts.slice(0,-1), active, now), null)
        compare(Accounts.nextAccount(accounts, next, now), null)
    }
    function test_subscriptions() {
        const tab=withText(panel, "Subscriptions")
        verify(tab !== null)
        tab.click()
        tryVerify(()=>withText(panel,"Work")!==null)
        withText(panel,"Work").click()
        compare(fixture.selected,"123")
        withText(panel,"Cancel account setup").click()
        compare(fixture.action,"cancel claude 456")
        withText(panel,"Add account").click()
        const subscriptions = panel.children[2]
        compare(subscriptions.editProvider,"claude")
        verify(panel.implicitHeight>0)
    }
}
