# 07b_ba_map.R
# Generate BA map figures showing the 15 consolidated regions
# per interconnect, labeled with sf_id numbers
# Prerequisites: Run 00b_ba_mapping.R first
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

if (!requireNamespace("sf", quietly = TRUE)) install.packages("sf")
if (!requireNamespace("patchwork", quietly = TRUE)) install.packages("patchwork")
library(sf)
library(patchwork)

cat("Generating BA map figures...\n")

# --- Load shapefiles ---
# The archived polygons (SHAPE_FILES, set in 00_setup.R) are in lon/lat WGS84.
# For display they are projected to the Lambert Conformal Conic definition of
# the original NARR-matched shapefiles, so the maps look as in the original.
LCC_CRS <- paste0(
  'PROJCS["Lambert_Conformal_Conic",GEOGCS["GCS_WGS_1984",DATUM["D_unknown",',
  'SPHEROID["WGS84",6378137,298.257223563]],PRIMEM["Greenwich",0],',
  'UNIT["Degree",0.017453292519943295]],PROJECTION["Lambert_Conformal_Conic"],',
  'PARAMETER["standard_parallel_1",50],PARAMETER["standard_parallel_2",50],',
  'PARAMETER["latitude_of_origin",50],PARAMETER["central_meridian",-107],',
  'PARAMETER["false_easting",5632642.22547],PARAMETER["false_northing",4612545.65137],',
  'UNIT["Meter",1]]')
read_lcc <- function(path) {
  s <- st_read(path, quiet = TRUE)
  s$ID <- as.integer(s$ID)                     # stored as text in the lon/lat .dbf; must index 1..15
  s <- suppressWarnings(st_set_crs(s, 4326))   # file CRS is WGS84 lon/lat with an unnamed GEOGCS
  st_transform(s, LCC_CRS)
}
east_sf <- read_lcc(SHAPE_FILES[["east"]])
west_sf <- read_lcc(SHAPE_FILES[["west"]])

# --- Load BA mapping for labels ---
BA_MAP <- readRDS(file.path(OUT_DIR, "ba_mapping.RDS"))

# Add short labels to shapefiles
east_sf$sf_id <- east_sf$ID
west_sf$sf_id <- west_sf$ID

east_labels <- BA_MAP[BA_MAP$IC == "East", c("sf_id", "ba_codes")]
west_labels <- BA_MAP[BA_MAP$IC == "West", c("sf_id", "ba_codes")]

east_sf <- merge(east_sf, east_labels, by = "sf_id")
west_sf <- merge(west_sf, west_labels, by = "sf_id")

# Compute centroids for labeling
east_centroids <- st_centroid(st_geometry(east_sf))
east_coords <- st_coordinates(east_centroids)
east_sf$label_x <- east_coords[, 1]
east_sf$label_y <- east_coords[, 2]

west_centroids <- st_centroid(st_geometry(west_sf))
west_coords <- st_coordinates(west_centroids)
west_sf$label_x <- west_coords[, 1]
west_sf$label_y <- west_coords[, 2]

# --- Load in-sample results to color by best dataset ---
insample <- readRDS(file.path(OUT_DIR, "insample_results.RDS"))

# Determine best dataset for each BA (weather model)
east_best <- character(N_BA)
west_best <- character(N_BA)
for (i in 1:N_BA) {
  era5_e <- insample$east_era5$adjr2[i, 2]
  narr_e <- insample$east_narr$adjr2[i, 2]
  merra2_e <- insample$east_merra2$adjr2[i, 2]
  east_best[i] <- c("ERA5-Land", "NARR", "MERRA2")[which.max(c(era5_e, narr_e, merra2_e))]

  era5_w <- insample$west_era5$adjr2[i, 2]
  narr_w <- insample$west_narr$adjr2[i, 2]
  merra2_w <- insample$west_merra2$adjr2[i, 2]
  west_best[i] <- c("ERA5-Land", "NARR", "MERRA2")[which.max(c(era5_w, narr_w, merra2_w))]
}

east_sf$best_dataset <- east_best[east_sf$sf_id]
west_sf$best_dataset <- west_best[west_sf$sf_id]

# --- Figure: BA regions with sf_id labels ---
# Color palette for sf_id
n_colors <- 15
ba_palette <- scales::hue_pal()(n_colors)

p_east_id <- ggplot(east_sf) +
  geom_sf(aes(fill = as.factor(sf_id)), color = "white", linewidth = 0.5) +
  geom_text(aes(x = label_x, y = label_y, label = sf_id),
            size = 3, fontface = "bold") +
  scale_fill_manual(values = ba_palette, guide = "none") +
  labs(title = "East Interconnect: 15 Consolidated BAs") +
  THEME_PUB +
  theme(axis.text = element_blank(), axis.ticks = element_blank(),
        axis.title = element_blank(), panel.grid = element_blank())

p_west_id <- ggplot(west_sf) +
  geom_sf(aes(fill = as.factor(sf_id)), color = "white", linewidth = 0.5) +
  geom_text(aes(x = label_x, y = label_y, label = sf_id),
            size = 3, fontface = "bold") +
  scale_fill_manual(values = ba_palette, guide = "none") +
  labs(title = "West Interconnect: 15 Consolidated BAs") +
  THEME_PUB +
  theme(axis.text = element_blank(), axis.ticks = element_blank(),
        axis.title = element_blank(), panel.grid = element_blank())

fig_ba_id <- p_east_id + p_west_id
save_fig(file.path(FIG_DIR, "fig_ba_map_ids.pdf"), fig_ba_id,
       width = 14, height = 6, units = "in")
cat("  Saved fig_ba_map_ids.pdf\n")

# --- Figure: BA regions colored by best-performing dataset ---
p_east_best <- ggplot(east_sf) +
  geom_sf(aes(fill = best_dataset), color = "white", linewidth = 0.5, show.legend = TRUE) +
  geom_text(aes(x = label_x, y = label_y, label = sf_id),
            size = 3, fontface = "bold") +
  scale_fill_manual(values = COLORS, limits = names(COLORS)) +   # same levels in both panels: one legend
  labs(title = "East IC: Best Dataset (Weather Model)", fill = "Best Dataset") +
  THEME_PUB +
  theme(axis.text = element_blank(), axis.ticks = element_blank(),
        axis.title = element_blank(), panel.grid = element_blank(),
        legend.position = "bottom")

p_west_best <- ggplot(west_sf) +
  geom_sf(aes(fill = best_dataset), color = "white", linewidth = 0.5, show.legend = TRUE) +
  geom_text(aes(x = label_x, y = label_y, label = sf_id),
            size = 3, fontface = "bold") +
  scale_fill_manual(values = COLORS, limits = names(COLORS)) +   # same levels in both panels: one legend
  labs(title = "West IC: Best Dataset (Weather Model)", fill = "Best Dataset") +
  THEME_PUB +
  theme(axis.text = element_blank(), axis.ticks = element_blank(),
        axis.title = element_blank(), panel.grid = element_blank(),
        legend.position = "bottom")

fig_ba_best <- p_east_best + p_west_best + plot_layout(guides = "collect") &
  theme(legend.position = "bottom")
save_fig(file.path(FIG_DIR, "fig_ba_map_best_dataset.pdf"), fig_ba_best,
       width = 14, height = 6, units = "in")
cat("  Saved fig_ba_map_best_dataset.pdf\n")

cat("\nBA map figures generated.\n")
