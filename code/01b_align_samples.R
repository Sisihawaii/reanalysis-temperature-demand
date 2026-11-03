# 01b_align_samples.R
# Align samples: restrict to hours present in ALL THREE datasets
# Also loads the optimal spline DF from the published paper
# Run AFTER 01_load_data.R, BEFORE any analysis scripts (02-08)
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
source(file.path(CODE_DIR, "functions.R"))

cat("Aligning samples across datasets...\n")

# Load raw data
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data.RDS"))

# --- Step 1: For each region x BA, keep only hours present in all 3 datasets ---

align_datasets <- function(era5, narr, merra2, region_label) {
  ba_ids <- sort(unique(era5$sf_id))
  n_removed_total <- 0

  for (ba_id in ba_ids) {
    # Get date_time for each dataset
    dt_era5   <- era5[sf_id == ba_id, date_time]
    dt_narr   <- narr[sf_id == ba_id, date_time]
    dt_merra2 <- merra2[sf_id == ba_id, date_time]

    # Intersection
    common <- intersect(intersect(dt_era5, dt_narr), dt_merra2)
    n_before <- max(length(dt_era5), length(dt_narr), length(dt_merra2))
    n_removed <- n_before - length(common)
    n_removed_total <- n_removed_total + n_removed

    # Filter each dataset to common hours
    era5   <- era5[!(sf_id == ba_id & !date_time %in% common), ]
    narr   <- narr[!(sf_id == ba_id & !date_time %in% common), ]
    merra2 <- merra2[!(sf_id == ba_id & !date_time %in% common), ]
  }

  cat(sprintf("  %s: removed %d total obs to align samples\n",
              region_label, n_removed_total))

  # Later scripts pair the products row by row, so the rows must line up exactly
  setkey(era5, sf_id, date_time); setkey(narr, sf_id, date_time); setkey(merra2, sf_id, date_time)
  keys <- function(dt) dt[, .(sf_id, date_time)]
  stopifnot(!anyDuplicated(keys(era5)), identical(keys(era5), keys(narr)), identical(keys(era5), keys(merra2)))

  return(list(era5 = era5, narr = narr, merra2 = merra2))
}

# Align East
aligned_east <- align_datasets(
  ALL_DATA$east$era5, ALL_DATA$east$narr, ALL_DATA$east$merra2, "East IC"
)

# Align West
aligned_west <- align_datasets(
  ALL_DATA$west$era5, ALL_DATA$west$narr, ALL_DATA$west$merra2, "West IC"
)

# Align ERCOT
aligned_ercot <- align_datasets(
  ALL_DATA$ercot$era5, ALL_DATA$ercot$narr, ALL_DATA$ercot$merra2, "ERCOT"
)

# Rebuild ALL_DATA with aligned samples
ALL_DATA_ALIGNED <- list(
  east  = aligned_east,
  west  = aligned_west,
  ercot = aligned_ercot
)

# --- Verify alignment ---
cat("\n=== Verification: sample sizes after alignment ===\n")
for (reg in c("east", "west", "ercot")) {
  for (ds in c("era5", "narr", "merra2")) {
    dt <- ALL_DATA_ALIGNED[[reg]][[ds]]
    cat(sprintf("  %s %-8s: %d rows\n", reg, ds, nrow(dt)))
  }
}

# Verify baseline R² is now IDENTICAL
cat("\n=== Baseline R² after alignment (should be identical) ===\n")
for (ds in c("era5", "narr", "merra2")) {
  ba1 <- ALL_DATA_ALIGNED$east[[ds]][sf_id == 1, ]
  fit <- lm(log(demand) ~ trend1 + ns(hour, df=5)*ns(yhour, df=5)*factor(weekdaynum),
            data = ba1)
  cat(sprintf("  %-8s BA1 East: adj.R2 = %.8f  (n=%d)\n",
              ds, summary(fit)$adj.r.squared, nrow(ba1)))
}

# --- Step 2: Load optimal splines from published paper ---
cat("\n=== Loading optimal spline DF from Roberts et al. (2022) ===\n")

SPLINES_OPT <- list()

if (file.exists(DATA_PATHS$splines_east)) {
  opt_e <- readRDS(DATA_PATHS$splines_east)
  SPLINES_OPT$east <- data.frame(
    BA = 1:15,
    hour_df = sapply(opt_e, `[`, 1),
    yhour_df = sapply(opt_e, `[`, 2)
  )
  cat("  East IC optimal splines:\n")
  print(SPLINES_OPT$east)
}

if (file.exists(DATA_PATHS$splines_west)) {
  opt_w <- readRDS(DATA_PATHS$splines_west)
  SPLINES_OPT$west <- data.frame(
    BA = 1:15,
    hour_df = sapply(opt_w, `[`, 1),
    yhour_df = sapply(opt_w, `[`, 2)
  )
  cat("\n  West IC optimal splines:\n")
  print(SPLINES_OPT$west)
}

# There is no optimal set for ERCOT, so the optimal-spline comparison (02b) covers the
# Eastern and Western Interconnects. (splines_east_opt.RDS in data/ba_inputs/ is an earlier
# version of the East set and is not used.)

# --- Save aligned data and spline info ---
saveRDS(ALL_DATA_ALIGNED, file.path(OUT_DIR, "all_data_aligned.RDS"))
saveRDS(SPLINES_OPT, file.path(OUT_DIR, "splines_optimal.RDS"))

cat("\nSample alignment complete.\n")
cat("Use output/all_data_aligned.RDS for all downstream analysis.\n")
