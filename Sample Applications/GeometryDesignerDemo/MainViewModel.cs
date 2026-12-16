using System.Windows;
using System.Windows.Controls;
using System.Windows.Shapes;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;

namespace GeometryDesignerDemo
{
    public partial class MainViewModel : ObservableRecipient
    {
        [ObservableProperty]
        private int selectedGeometryIndex;

        [ObservableProperty]
        private string xamlText = string.Empty;

        [ObservableProperty]
        private string xamlButtonText = "Show XAML";

        [ObservableProperty]
        private bool isXamlVisible;

        [RelayCommand]
        private void Initialize(MainWindow window) => window.OnUiReady();

        [RelayCommand]
        private void Resize(MainWindow window) => window.Window1_SizeChanged();

        [RelayCommand]
        private void ToggleXaml(MainWindow window) => window.OnShowHideXaml();

        [RelayCommand]
        private void GeometrySelectionChanged(MainWindow window) => window.OnGeometrySelectionChange();

        [RelayCommand]
        private void InsertGeometry(Button button)
        {
            ((MainWindow)Window.GetWindow(button)).OnInsertGeometry(button);
        }

        [RelayCommand]
        private void DesignerPaneMouseLeave(MainWindow window) => window.DesignerPane_MouseLeave();

        [RelayCommand]
        private void PathMouseEnter(Path path)
        {
            ((MainWindow)Window.GetWindow(path)).Path_MouseEnter(path);
        }

        [RelayCommand]
        private void ControlPointMouseLeftButtonDown(Ellipse controlPoint)
        {
            ((MainWindow)Window.GetWindow(controlPoint)).ControlPoint_MouseLeftButtonDown(controlPoint);
        }

        [RelayCommand]
        private void ControlPointMouseLeftButtonUp(Ellipse controlPoint)
        {
            ((MainWindow)Window.GetWindow(controlPoint)).ControlPoint_MouseLeftButtonUp(controlPoint);
        }

        [RelayCommand]
        private void ControlPointMouseMove(Ellipse controlPoint)
        {
            ((MainWindow)Window.GetWindow(controlPoint)).ControlPoint_MouseMove(controlPoint);
        }
    }
}
