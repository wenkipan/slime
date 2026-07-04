using SlimeBottle.Data;
using SlimeBottle.Runtime;

public interface IUiPanel
{
    void InitializePanel(Main main);
    void Refresh(GameState state);
}
