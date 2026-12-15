# 10e_coarsening_temp_diff.R
# How much does block-averaging change the BA-level temperature series?
#
# Section 4.4 says that, after population weighting to the BA scale, the coarsened ERA5-Land
# temperature series differ from the native one by only 0.03 to 0.37 degrees C on average,
# against mean absolute differences of 1.1 to 1.3 degrees C between ERA5-Land and either other
# product (temp_bias.csv, script 01c). This script computes the first set of numbers: for each
# BA, the mean absolute hourly difference between the BA-level temperature of each coarsening
# arm (0.3 degrees, script 10; 0.5 degrees, script 10b; and the native 0.1 degree control of
# script 10c) and the ERA5-Land temperature of the aligned analysis sample (01b), on the hours
# common to both, averaged over the BAs of each interconnect.
#
# Reads output/all_data_aligned.RDS (01b) and output/DW{e15,w15,ercot}_era5_{coarse,coarse5x,
# native_control}.RDS (10, 10b, 10c). Writes output/tables/coarsening_temp_diff.csv (one row per
# region and arm: the BA-mean, minimum and maximum of the mean absolute difference, in degrees C)
# and output/tables/coarsening_temp_diff_by_ba.csv (one row per BA and arm).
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

ARMS   <- c(coarse         = "ERA5-Land block-averaged to 0.3 degrees (3x3; script 10)",
            coarse5x       = "ERA5-Land block-averaged to 0.5 degrees (5x5; script 10b)",
            native_control = "ERA5-Land native 0.1 degree control (script 10c)")
PREFIX <- c(east = "DWe15", west = "DWw15", ercot = "DWercot")

cat("Coarsening: BA-level temperature of each arm against the ERA5-Land series of the aligned sample\n")
aligned <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

by_ba <- list()
for (reg in names(PREFIX)) {
  native <- aligned[[reg]]$era5[, .(sf_id, date_time, temp_native = temp)]
  for (arm in names(ARMS)) {
    f <- file.path(OUT_DIR, sprintf("%s_era5_%s.RDS", PREFIX[[reg]], arm))
    if (!file.exists(f)) stop("missing ", f, " (run scripts 10c, 10 and 10b first)")
    d <- readRDS(f)[, .(sf_id, date_time, temp_arm = temp)]
    m <- merge(native, d, by = c("sf_id", "date_time"))
    # the arm files cover the aligned sample; allow at most 0.1% of hours to be missing
    stopifnot(nrow(m) >= 0.999 * nrow(native), uniqueN(m$sf_id) == uniqueN(native$sf_id))
    by_ba[[length(by_ba) + 1]] <- m[, .(region = reg, arm = arm, hours = .N,
                                        mean_abs_diff_c = mean(abs(temp_arm - temp_native)),
                                        mean_diff_c     = mean(temp_arm - temp_native)),
                                    by = sf_id]
  }
}
by_ba <- rbindlist(by_ba)[order(region, arm, sf_id)]
setcolorder(by_ba, c("region", "arm", "sf_id"))

summ <- by_ba[, .(n_ba = .N, hours_per_ba = round(mean(hours)),
                  mean_abs_diff_c = mean(mean_abs_diff_c),
                  min_ba_mean_abs_diff_c = min(mean_abs_diff_c),
                  max_ba_mean_abs_diff_c = max(mean_abs_diff_c),
                  mean_diff_c = mean(mean_diff_c)),
              by = .(region, arm)]
summ[, arm_label := unname(ARMS[arm])]
setcolorder(summ, c("region", "arm", "arm_label"))
summ <- summ[order(factor(region, levels = names(PREFIX)), factor(arm, levels = names(ARMS)))]

fwrite(summ,  file.path(TABLE_DIR, "coarsening_temp_diff.csv"))
fwrite(by_ba, file.path(TABLE_DIR, "coarsening_temp_diff_by_ba.csv"))

cat("\nMean absolute hourly difference from the native ERA5-Land BA temperature (degrees C), BA mean [min, max]:\n")
print(summ[, .(region, arm, n_ba, hours_per_ba,
               mean_abs_diff_c = round(mean_abs_diff_c, 3),
               min_ba = round(min_ba_mean_abs_diff_c, 3), max_ba = round(max_ba_mean_abs_diff_c, 3))])
cat("\nWritten:", file.path(TABLE_DIR, "coarsening_temp_diff.csv"), "and coarsening_temp_diff_by_ba.csv\n")
