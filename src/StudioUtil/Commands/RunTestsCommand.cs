using System;
using System.Threading;
using System.Threading.Tasks;
using Community.VisualStudio.Toolkit;
using Microsoft.VisualStudio.Shell;
using StudioUtil.Testing;

namespace StudioUtil.Commands;

[Command(PackageIds.RunTestsCommand)]
internal sealed class RunTestsCommand : BaseCommand<RunTestsCommand>
{
    protected override async Task ExecuteAsync(OleMenuCmdEventArgs e)
    {
        var service = await AsyncServiceProvider.GlobalProvider.GetServiceAsync(typeof(EnvDTE.DTE));
        await ThreadHelper.JoinableTaskFactory.SwitchToMainThreadAsync();
        if (service is not EnvDTE80.DTE2 dte || dte.ToolWindows.SolutionExplorer.SelectedItems is not Array { Length: 1 } items)
            return;

        // Opening the runner moves focus away from Solution Explorer.
        var item = (EnvDTE.UIHierarchyItem)items.GetValue(items.GetLowerBound(0));
        string? projectPath;
        switch (item.Object)
        {
            case EnvDTE.Solution:
                projectPath = null;
                break;
            case EnvDTE.Project project when project.FullName.EndsWith(".csproj", StringComparison.OrdinalIgnoreCase):
                projectPath = project.FullName;
                break;
            default:
                await VS.MessageBox.ShowWarningAsync("StudioUtil Tests", "Select a solution or a loaded C# project.");
                return;
        }

        var control = await TestRunnerHost.ShowAsync(CancellationToken.None);
        await ThreadHelper.JoinableTaskFactory.SwitchToMainThreadAsync();
        control.StartExplorerRun(projectPath);
    }
}
