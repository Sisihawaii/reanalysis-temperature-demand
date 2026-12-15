# 07b_ba_map.R
# Map of the 15 consolidated balancing authority regions per interconnect (appendix figure):
# each region on its own, colored, against the outline of its interconnect, one panel per region
# with its sf_id number in the panel title (the layout of the dissertation's appendix maps).
# The archived polygons are unions of fine population cells (1.5 million vertices in the East);
# for display, parts under 25 km2 are dropped (0.05% of the area) and the outlines simplified
# with a 1 km tolerance (0.002 in at print scale), which keeps the figure at about 0.4 MB.
# Prerequisites: none beyond the archived shapefiles (SHAPE_FILES in 00_setup.R).
# Output: figures/fig_ba_regions_each.pdf
# ============================================================

# Locate code/ whether this file is source()d or run with Rscript (any working directory)
CODE_DIR <- local({
  d <- NULL
  for (fr in rev(sys.frames())) {
    if (exists("ofile", envir = fr, inherits = FALSE)) { d <- dirname(get("ofile", envir = fr)); break }
  }
  if (is.null(d) && Sys.getenv("CH3_ROOT") != "") d <- file.path(Sys.getenv("CH3_ROOT"), "code")
  if (is.null(d)) {
    f <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
    if (length(f)) d <- dirname(f[1])
  }
  if (is.null(d)) "code" else d
})
source(file.path(CODE_DIR, "00_setup.R"))
source(file.path(CODE_DIR, "functions.R"))   # LCC_CRS, read_lcc(), simplify_for_display()

if (!requireNamespace("sf", quietly = TRUE)) install.packages("sf")
if (!requireNamespace("patchwork", quietly = TRUE)) install.packages("patchwork")
library(sf)
library(patchwork)

cat("Generating the BA map figure...\n")

# --- Load shapefiles (projected to the original Lambert Conformal Conic; display geometry, see header) ---
east_sf <- simplify_for_display(read_lcc(SHAPE_FILES[["east"]]))
west_sf <- simplify_for_display(read_lcc(SHAPE_FILES[["west"]]))
stopifnot(nrow(east_sf) == N_BA, nrow(west_sf) == N_BA, east_sf$ID == 1:N_BA, west_sf$ID == 1:N_BA)

# --- Figure: each region on its own against the outline of its interconnect ---
ba_palette <- scales::hue_pal()(N_BA)
each_block <- function(s, title) {
  outline <- st_sf(geometry = st_simplify(st_union(st_geometry(s)), dTolerance = 3000))   # no ID: drawn in every panel
  s$panel <- factor(s$ID, levels = 1:N_BA)
  ggplot() +
    geom_sf(data = outline, fill = "grey92", color = "grey65", linewidth = 0.2) +
    geom_sf(data = s, aes(fill = as.factor(ID)), color = NA) +
    facet_wrap(~ panel, ncol = 5) +
    scale_fill_manual(values = ba_palette, guide = "none") +
    labs(title = title) +
    THEME_PUB +
    theme(axis.text = element_blank(), axis.ticks = element_blank(), axis.title = element_blank(),
          panel.grid = element_blank(), strip.text = element_text(face = "bold", size = 9),
          panel.spacing = unit(3, "pt"))
}
fig_each <- each_block(east_sf, "East Interconnect") / each_block(west_sf, "West Interconnect")
f <- file.path(FIG_DIR, "fig_ba_regions_each.pdf")
save_fig(f, fig_each, width = 6.5, height = 8.4, units = "in")
cat(sprintf("  Saved fig_ba_regions_each.pdf (%.0f KB)\n", file.size(f) / 1024))

cat("\nBA map figure generated.\n")
