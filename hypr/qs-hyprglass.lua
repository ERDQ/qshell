-- -----------------------------------------------------
-- qs-hyprglass.lua - hyprglass glass for the Quickshell shell (installed by install.sh)
-- https://github.com/ERDQ/hyprglass  (qshell fork of hyprnux/hyprglass with the region AA patch, written with AI)
--
-- The shell uses no compositor blur. The island (and the notification cards under it) asks for a
-- background effect only to say WHERE the glass goes; hyprglass draws its "glass" preset there and,
-- with layers.manage_blur (on by default), Hyprland's own blur is never used for these layers.
--
-- Loaded from hyprland.lua with:  require("qs-hyprglass")
-- -----------------------------------------------------
if hl.plugin.hyprglass then
    local hg = hl.plugin.hyprglass

    hg.config({
        layers = { enabled = true, manage_blur = true },
    })

    -- the island: glass exactly in the region the shell requests (pill + notification cards), nothing else
    -- (the soft shadow around it never gets glass). Config > Effects > Glass off = no request = no glass.
    -- No preset of its own: the island uses whatever hyprglass uses (default_preset / layers.preset in hyprland.lua).
    -- mask_threshold/mask_feather: the region is only the coarse area, the pill's own antialiased alpha cuts the edge
    -- (needs the qshell fork, github.com/ERDQ/hyprglass, which install.sh --glass installs; stock hyprglass ignores them in region mode).
    -- 0.25 is above the shadow's alpha (up to shadow level ~50) and below the pill's (glass opacity >= 30 %).
    hg.layer("qs-dynamic-island", { mask_mode = "region", mask_threshold = 0.25, mask_feather = 0.2 })

    -- the fetch desktop widget: glass where its content is visible
    hg.layer("qs-widget-fetch", { preset = "glass", mask_threshold = 0.05 })
end
