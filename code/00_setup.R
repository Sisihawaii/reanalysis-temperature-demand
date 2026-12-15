# 00_setup.R
# Configuration: paths, libraries, and global settings
# Run this FIRST before any other script
# ============================================================

# --- Required packages ---
# Install any missing packages before running (splines ships with base R;
# terra and ncdf4 are needed only by scripts 10, 10b, 10c and 11):
# install.packages(c("tidyverse", "data.table", "lubridate", "ggplot2",
#                    "gridExtra", "foreach", "doParallel", "xtable",
#                    "patchwork", "sf", "terra", "ncdf4"))

library(tidyverse)
library(data.table)
library(splines)
library(lubridate)
library(ggplot2)
library(gridExtra)
library(foreach)
library(doParallel)

# --- Paths ---
# Project root: CH3_ROOT env var if set; otherwise the parent of the directory
# holding this file, found whether it is source()d or run with Rscript from
# any working directory; last resort: the working directory.
.setup_dir <- local({
  d <- NULL
  for (fr in rev(sys.frames())) {                      # nearest enclosing source() call
    if (exists("ofile", envir = fr, inherits = FALSE)) { d <- dirname(get("ofile", envir = fr)); break }
  }
  if (is.null(d)) {                                    # Rscript code/<script>.R
    f <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
    if (length(f)) d <- dirname(f[1])
  }
  d
})
if (Sys.getenv("CH3_ROOT") != "") {
  PROJECT_ROOT <- Sys.getenv("CH3_ROOT")
} else if (!is.null(.setup_dir)) {
  PROJECT_ROOT <- normalizePath(file.path(.setup_dir, ".."))
} else {
  PROJECT_ROOT <- getwd()
}

# Input data directory (READ-ONLY). Default: data/ inside the project root;
# see data/README.md for the expected layout. Override with CH3_DATA_DIR.
DATA_DIR <- Sys.getenv("CH3_DATA_DIR", unset = file.path(PROJECT_ROOT, "data"))

# Components of DATA_DIR. The large components (ERA5-Land NetCDFs, cell-level
# NARR/MERRA2 temperatures) can be kept elsewhere via their own variables.
BA_INPUT_DIR  <- file.path(DATA_DIR, "ba_inputs")                  # BA-level inputs (Zenodo archive)
SHAPE_DIR     <- file.path(DATA_DIR, "shapefiles")                 # 15-BA polygons, lon/lat (Zenodo archive)
POP_FILE      <- file.path(DATA_DIR, "population", "uspop10.tif")  # SEDAC 2010 population grid (Zenodo archive)
ERA5LAND_DIR  <- Sys.getenv("CH3_ERA5LAND_DIR",  unset = file.path(DATA_DIR, "era5land"))        # 36 monthly NetCDFs
COARSEN3X_DIR <- Sys.getenv("CH3_COARSEN3X_DIR", unset = file.path(ERA5LAND_DIR, "coarsened_3x"))
COARSEN5X_DIR <- Sys.getenv("CH3_COARSEN5X_DIR", unset = file.path(ERA5LAND_DIR, "coarsened_5x"))
CELL_DIR      <- Sys.getenv("CH3_CELL_DIR",      unset = file.path(DATA_DIR, "cells"))           # NARR/MERRA2 cell-level temperatures
LATER_DIR     <- file.path(DATA_DIR, "later_period")               # BA-level demand and weather for 2019-2020 (Zenodo archive)
LATER_RAW_DIR <- Sys.getenv("CH3_LATER_RAW_DIR", unset = file.path(DATA_DIR, "later_period_raw"))  # raw downloads from which code/later_period/ rebuilds LATER_DIR
PERTURB_DIR   <- file.path(DATA_DIR, "perturbation")               # archived copy of the BA-level perturbation intermediate (Zenodo archive)

# Output directory for new results
OUT_DIR    <- file.path(PROJECT_ROOT, "output")
TABLE_DIR  <- file.path(OUT_DIR, "tables")
FIG_DIR    <- file.path(OUT_DIR, "figures")
CODE_DIR   <- file.path(PROJECT_ROOT, "code")

# Create output dirs if they don't exist
dir.create(TABLE_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(FIG_DIR, recursive = TRUE, showWarnings = FALSE)

# --- Data file paths (read-only inputs; see data/README.md) ---
DATA_PATHS <- list(
  # ERA5-Land demand-weather combined (East / West, 15 BAs each)
  era5_east  = file.path(BA_INPUT_DIR, "DWe15_era5.RDS"),
  era5_west  = file.path(BA_INPUT_DIR, "DWw15_era5.RDS"),
  # NARR demand-weather combined
  narr_east  = file.path(BA_INPUT_DIR, "DWe15_narr.RDS"),
  narr_west  = file.path(BA_INPUT_DIR, "DWw15_narr.RDS"),
  # MERRA2 demand-weather combined
  merra2_east = file.path(BA_INPUT_DIR, "DWe15_merra2.RDS"),
  merra2_west = file.path(BA_INPUT_DIR, "DWw15_merra2.RDS"),
  # ERCOT demand-weather combined (all three datasets)
  ercot_era5   = file.path(BA_INPUT_DIR, "DWercot_era5.RDS"),
  ercot_narr   = file.path(BA_INPUT_DIR, "DWercot_narr.RDS"),
  ercot_merra2 = file.path(BA_INPUT_DIR, "DWercot_merra2.RDS"),
  # Hourly demand only; used to rebuild DW files in the coarsening scripts (10, 10b, 10c)
  demand_east = file.path(BA_INPUT_DIR, "demand15e_new.RDS"),
  demand_west = file.path(BA_INPUT_DIR, "demand15w_new.RDS"),
  # BA identification: EIA <-> shapefile crosswalk and aggregation IDs (00b)
  crosswalk  = file.path(BA_INPUT_DIR, "eia_sf_match.tsv"),
  ids_dir    = file.path(BA_INPUT_DIR, "ids"),
  # BA-specific optimal spline df from Roberts et al. (2022) (01b)
  splines_east     = file.path(BA_INPUT_DIR, "splines_opt_e.RDS"),
  splines_west     = file.path(BA_INPUT_DIR, "splines_opt_w.RDS"),
  splines_east_opt = file.path(BA_INPUT_DIR, "splines_east_opt.RDS")
)

# 15-BA polygons (lon/lat WGS84), used for maps (07b) and raster extraction (10-11)
SHAPE_FILES <- c(
  east  = file.path(SHAPE_DIR, "east_15.shp"),
  west  = file.path(SHAPE_DIR, "west_15.shp"),
  ercot = file.path(SHAPE_DIR, "ercot.shp")
)

# Cell-level hourly temperatures and cell -> BA population weights from the
# original NARR and MERRA2 preprocessing (script 11 only)
CELL_FILES <- list(
  merra2_temp = file.path(CELL_DIR, "merra2_temp_by_cell.RDS"),
  merra2_pop  = file.path(CELL_DIR, "merra2_popweight.RDS"),
  narr_temp   = file.path(CELL_DIR, "narr_temp_by_cell.RDS"),
  narr_pop    = file.path(CELL_DIR, "narr_popweight.RDS")
)

# BA-level inputs of the out-of-period validation (script 12): hourly demand and each product's
# population-weighted temperature and degree hours for 2019-2020, built by code/later_period/
LATER_PRODUCTS <- c("era5", "narr", "merra2")
LATER_FILES <- c(
  list(demand = file.path(LATER_DIR, "demand_later.RDS")),
  setNames(as.list(file.path(LATER_DIR, sprintf("weather_later_%s.RDS", LATER_PRODUCTS))), LATER_PRODUCTS)
)

# The BA-level intermediate of the perturbation analysis (baseline and perturbed degree hours
# per BA-hour and product, built by stage 1 of script 11 from the cell-level files). Stage 2
# of script 11 and scripts 11b-11d read it from output/intermediate/ if stage 1 has run here,
# otherwise from the copy in the Zenodo archive, so that the warming results can be
# regenerated without the cell-level files.
perturbation_intermediate <- function() {
  f <- file.path(OUT_DIR, "intermediate", "perturbation_ba_degree_hours.RDS")
  if (file.exists(f)) return(f)
  g <- file.path(PERTURB_DIR, "perturbation_ba_degree_hours.RDS")
  if (file.exists(g)) return(g)
  stop("perturbation_ba_degree_hours.RDS not found in output/intermediate/ or ", PERTURB_DIR,
       ": run stage 1 of 11_perturbation_analysis.R (needs data/cells/) or unzip the Zenodo archive into data/")
}

# Verify the BA-level inputs exist (scripts 00b-09 and 12). The coarsening and
# perturbation scripts check their own additional inputs when they run.
cat("Checking data file availability:\n")
for (nm in names(DATA_PATHS)) {
  exists <- file.exists(DATA_PATHS[[nm]])
  cat(sprintf("  %-17s %s  %s\n", nm, ifelse(exists, "[OK]", "[MISSING]"), DATA_PATHS[[nm]]))
}
for (nm in names(LATER_FILES)) {
  exists <- file.exists(LATER_FILES[[nm]])
  cat(sprintf("  %-17s %s  %s\n", paste0("later_", nm), ifelse(exists, "[OK]", "[MISSING]"), LATER_FILES[[nm]]))
}

# --- Model settings ---
# Fixed spline degrees of freedom (matching original Chapter 3 analysis)
HOUR_DF  <- 5
YHOUR_DF <- 5

# Number of BAs per interconnect
N_BA <- 15

# Years in sample
YEARS <- 2016:2018

# Later years of the out-of-period validation (script 12)
LATER_YEARS <- 2019:2020

# --- Regression formula components ---
# These are used consistently across all scripts
BASELINE_FORMULA <- log(demand) ~ trend1 +
  ns(hour, df = HOUR_DF) * ns(yhour, df = YHOUR_DF) * factor(weekdaynum)

WEATHER_FORMULA <- log(demand) ~ trend1 +
  ns(hour, df = HOUR_DF) * ns(yhour, df = YHOUR_DF) * factor(weekdaynum) +
  cdh_18 + hdh_18

CLIMATE_FORMULA <- log(demand) ~ trend1 +
  ns(hour, df = HOUR_DF) * ns(yhour, df = YHOUR_DF) * factor(weekdaynum) +
  cdh_18 + hdh_18 + climH + climC

# --- Dataset metadata ---
DATASET_INFO <- data.frame(
  dataset = c("ERA5-Land", "NARR", "MERRA2"),
  short   = c("era5", "narr", "merra2"),
  spatial_res = c("9 km", "32 km", "50 km"),
  temporal_res = c("1 hour", "3 hours", "1 hour"),
  source = c("ECMWF", "NCEP/NOAA", "NASA GMAO"),
  coverage = c("1950-present", "1979-present", "1980-present"),
  stringsAsFactors = FALSE
)

# --- Plotting theme ---
THEME_PUB <- theme_bw() +
  theme(
    text = element_text(size = 11),
    plot.title = element_text(size = 12, face = "bold"),
    axis.title = element_text(size = 11),
    legend.title = element_text(size = 10),
    legend.text = element_text(size = 9),
    panel.grid.minor = element_blank()
  )

# Dataset colors (consistent across all figures)
COLORS <- c("ERA5-Land" = "#E41A1C", "NARR" = "#377EB8", "MERRA2" = "#4DAF4A")

# Save figures with the Cairo PDF device, which embeds the fonts (the default pdf() device
# leaves Helvetica and Symbol unembedded, which journal production systems reject)
save_fig <- function(filename, plot, ...) ggsave(filename, plot, device = cairo_pdf, ...)

cat("\nSetup complete. All paths and settings configured.\n")
