namespace SoliBee.Core.Services;

/// <summary>Games still being built, shown only in local Debug builds.</summary>
public static class Features
{
    // Beekeeper is in development (Leah, 2026-12-22): hidden from published Release builds
    // (game picker, Help, last-game restore) until it's ready. Debug builds still show it.
#if DEBUG
    public const bool BeekeeperEnabled = true;
#else
    public const bool BeekeeperEnabled = false;
#endif
}
