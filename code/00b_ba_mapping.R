# 00b_ba_mapping.R
# Create BA identification table mapping sf_id (1-15) to utility names
# Uses the crosswalk file and aggregation IDs from the original project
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

cat("Building BA identification table...\n")

# --- Load crosswalk from original project ---
crosswalk_path <- DATA_PATHS$crosswalk
if (!file.exists(crosswalk_path)) {
  stop("Crosswalk file not found: ", crosswalk_path)
}
crosswalk <- fread(crosswalk_path, sep = "\t")

# --- Load aggregation IDs ---
# Two-step mapping: polygon index -> eia crosswalk id -> BA name
# east_all/west_all: rowid (polygon index) -> sf_id (eia crosswalk id)
# east_15/west_15: rowid (dot-separated polygon indices) -> sf_id (consolidated 1-15)
ids_dir <- DATA_PATHS$ids_dir
east_15  <- readRDS(file.path(ids_dir, "east_15.RDS"))
east_all <- readRDS(file.path(ids_dir, "east_all.RDS"))
west_15  <- readRDS(file.path(ids_dir, "west_15.RDS"))
west_all <- readRDS(file.path(ids_dir, "west_all.RDS"))

# --- Build mapping: sf_id -> constituent BAs ---
build_ba_table <- function(ids_15, ids_all, crosswalk) {
  ba_table <- data.frame(
    sf_id = integer(),
    ba_codes = character(),
    primary_name = character(),
    region = character(),
    stringsAsFactors = FALSE
  )

  for (i in 1:nrow(ids_15)) {
    # Parse dot-separated polygon indices
    poly_ids <- as.integer(unlist(strsplit(ids_15$rowid[i], "[.]")))

    # Map polygon indices to eia crosswalk IDs via ids_all
    eia_ids <- ids_all[rowid %in% poly_ids, sf_id]

    # Look up BA names in crosswalk
    matched <- crosswalk[id %in% eia_ids, ]

    if (nrow(matched) > 0) {
      codes <- paste(sort(matched$ba), collapse = ", ")
      primary <- matched$eia_name[1]   # name of the first constituent in the crosswalk
      region_label <- paste(sort(unique(matched$region)), collapse = ", ")   # every constituent's region
    } else {
      codes <- paste("id:", paste(eia_ids, collapse = ","))
      primary <- "Unknown"
      region_label <- ""
    }

    ba_table <- rbind(ba_table, data.frame(
      sf_id = ids_15$sf_id[i],
      ba_codes = codes,
      primary_name = primary,
      region = region_label,
      stringsAsFactors = FALSE
    ))
  }
  return(ba_table)
}

east_ba <- build_ba_table(east_15, east_all, crosswalk)
east_ba$IC <- "East"
west_ba <- build_ba_table(west_15, west_all, crosswalk)
west_ba$IC <- "West"

cat("\n=== East Interconnect BA Mapping ===\n")
for (i in 1:nrow(east_ba)) {
  cat(sprintf("  sf_id %2d: %s\n", east_ba$sf_id[i], east_ba$ba_codes[i]))
}

cat("\n=== West Interconnect BA Mapping ===\n")
for (i in 1:nrow(west_ba)) {
  cat(sprintf("  sf_id %2d: %s\n", west_ba$sf_id[i], west_ba$ba_codes[i]))
}

# --- Combine and save ---
BA_MAP <- rbind(east_ba, west_ba)
fwrite(BA_MAP, file.path(TABLE_DIR, "ba_mapping.csv"))
saveRDS(BA_MAP, file.path(OUT_DIR, "ba_mapping.RDS"))

# --- Generate LaTeX table ---
if (!requireNamespace("xtable", quietly = TRUE)) install.packages("xtable")
library(xtable)

# East table
east_tex <- east_ba[, c("sf_id", "ba_codes", "region")]
names(east_tex) <- c("BA ID", "Constituent Utilities", "Region")
print(xtable(east_tex,
             caption = "East Interconnect: consolidated balancing authority regions. Region is the EIA-930 region of the constituent utilities.",
             label = "tab:ba_east"),
      include.rownames = FALSE,
      file = file.path(TABLE_DIR, "table_ba_east.tex"))

# West table
west_tex <- west_ba[, c("sf_id", "ba_codes", "region")]
names(west_tex) <- c("BA ID", "Constituent Utilities", "Region")
print(xtable(west_tex,
             caption = "West Interconnect: consolidated balancing authority regions. Region is the EIA-930 region of the constituent utilities.",
             label = "tab:ba_west"),
      include.rownames = FALSE,
      file = file.path(TABLE_DIR, "table_ba_west.tex"))

cat("\nBA mapping saved to output/ba_mapping.csv and LaTeX tables.\n")
