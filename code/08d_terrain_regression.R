# 08d_terrain_regression.R
# Does terrain explain where ERA5-Land's advantage is small?
#
# For each of the 31 regions this script computes, from a CONUS crop of the ETOPO 2022
# one-arc-minute elevation grid (NOAA NCEI) and the SEDAC population grid:
#   elev_mean_pw, elev_sd_pw   population-weighted mean and SD of elevation (land cells)
#   elev_sd                    unweighted SD of elevation over the region's land cells
#   relief_0p1/0p3/0p5_pw      population-weighted mean of the sub-grid elevation SD within
#                              0.1, 0.3 and 0.5 degree blocks (the scales of ERA5-Land, NARR
#                              and MERRA2): terrain that a product of that grid cannot resolve
#   area_km2                   polygon area (NAD83 / Conus Albers), mean_demand_mw
# and relates them to the out-of-sample results of the main analysis (Weather Model):
#   pct_era5_vs_narr           100 * (RMSE_ERA5-Land / RMSE_NARR - 1) from cv_results_all.csv
#   pct_era5_vs_merra2, dm_era5_narr (Diebold-Mariano statistic, dm_tests_all.csv)
#   coarse3x_r2_loss           R2 native - R2 block-averaged to 0.3 degrees (coarsening_experiment_full.csv)
# Spearman correlations and regressions by region and pooled (East and West with a region
# effect; ERCOT is one observation), HC3 standard errors.
# Reads data/terrain/etopo2022_60s_conus.tif (Zenodo archive; a CONUS crop of
# ETOPO_2022_v1_60s_N90W180_surface.tif from https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2022/,
# saved with terra: writeRaster(crop(rast("/vsicurl/<url>"), ext(-125, -66, 24, 50)), <file>)),
# data/population/uspop10.tif, data/shapefiles/, output/all_data_aligned.RDS and the three result
# files above (03, 04, 10b). Writes output/tables/terrain_by_ba.csv, terrain_correlations.csv,
# terrain_regressions.csv.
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
library(terra); library(sf); library(sandwich); library(lmtest)

ETOPO <- Sys.getenv("CH3_ETOPO_FILE", unset = file.path(DATA_DIR, "terrain", "etopo2022_60s_conus.tif"))
stopifnot(file.exists(ETOPO))
BOX <- ext(-125, -66, 24, 50)

# --- Elevation, land mask and population on the ETOPO grid ---
elev <- crop(rast(ETOPO), BOX)
names(elev) <- "elev"
cat(sprintf("ETOPO crop: %d x %d cells, %.4f degree\n", nrow(elev), ncol(elev), res(elev)[1]))
pop1km <- rast(POP_FILE)
pop <- tryCatch(resample(pop1km, elev, method = "sum"),
                error = function(e) resample(aggregate(pop1km, fact = 2, fun = "sum", na.rm = TRUE), elev, method = "bilinear"))
names(pop) <- "pop"
crs(pop) <- crs(elev)   # the SEDAC grid carries a different datum string for the same lon/lat coordinates
land <- !is.na(pop)                       # the SEDAC grid covers US land only
elev_land <- mask(elev, land, maskvalues = FALSE)
cat(sprintf("Population on the grid: %.1f million (SEDAC file: %.1f million)\n",
            global(pop, "sum", na.rm = TRUE)[[1]] / 1e6, global(pop1km, "sum", na.rm = TRUE)[[1]] / 1e6))

# Sub-grid relief: SD of land elevation within blocks of 0.1, 0.3 and 0.5 degrees, carried back
# to the ETOPO grid so that one extraction serves all layers
block_sd <- function(fact) {
  a <- aggregate(elev_land, fact = fact, fun = "sd", na.rm = TRUE)
  resample(a, elev, method = "near")
}
r1 <- block_sd(6);  names(r1) <- "relief_0p1"
r3 <- block_sd(18); names(r3) <- "relief_0p3"
r5 <- block_sd(30); names(r5) <- "relief_0p5"
stack <- c(elev_land, r1, r3, r5, pop)

# --- Regions ---
read_region <- function(reg) {
  s <- st_read(SHAPE_FILES[[reg]], quiet = TRUE)
  if (is.na(st_crs(s))) st_crs(s) <- 4326
  s$sf_id <- if (reg == "ercot") 1L else as.integer(s$ID)
  s$region <- reg
  s[, c("region", "sf_id", "geometry")]
}
regions <- do.call(rbind, lapply(names(SHAPE_FILES), read_region))
regions$area_km2 <- as.numeric(st_area(st_transform(regions, 5070))) / 1e6

# Cells whose centre lies in the polygon (exact coverage fractions of the detailed HIFLD-derived
# boundaries take far longer and change nothing at 1.8 km resolution); polygons are extracted one
# at a time so that overlaps between the ERCOT polygon and its neighbours count for both
t0 <- Sys.time()
ex <- rbindlist(lapply(seq_len(nrow(regions)), function(k) {
  e <- as.data.table(terra::extract(stack, vect(regions[k, ]), cells = FALSE, weights = FALSE, exact = FALSE))
  e[, ID := k]
  e
}))
cat(sprintf("Extraction: %d polygon-cells in %.1f min\n", nrow(ex), as.numeric(difftime(Sys.time(), t0, units = "mins"))))
ex[, `:=`(region = regions$region[ID], sf_id = regions$sf_id[ID])]
ex <- ex[!is.na(elev) & !is.na(pop)]
ex[, w := pop]                            # population of the cell (land cells only)
wsd <- function(x, w) { m <- sum(w * x) / sum(w); sqrt(sum(w * (x - m)^2) / sum(w)) }
terrain <- ex[, .(land_cells = .N, pop_million = sum(w) / 1e6,
                  elev_mean = mean(elev), elev_sd = sd(elev),
                  elev_mean_pw = sum(w * elev) / sum(w), elev_sd_pw = wsd(elev, w),
                  relief_0p1_pw = sum(w * relief_0p1, na.rm = TRUE) / sum(w[!is.na(relief_0p1)]),
                  relief_0p3_pw = sum(w * relief_0p3, na.rm = TRUE) / sum(w[!is.na(relief_0p3)]),
                  relief_0p5_pw = sum(w * relief_0p5, na.rm = TRUE) / sum(w[!is.na(relief_0p5)]),
                  pop_share_relief_0p3_over_200m = sum(w[!is.na(relief_0p3) & relief_0p3 > 200]) / sum(w)),
              by = .(region, sf_id)]
terrain <- merge(terrain, as.data.table(st_drop_geometry(regions))[, .(region, sf_id, area_km2)], by = c("region", "sf_id"))

# --- Outcomes from the main analysis ---
cv <- fread(file.path(TABLE_DIR, "cv_results_all.csv"))
cv <- dcast(cv[, .(region, sf_id = BA, dataset, rmse = weather_test_RMSE, r2 = weather_test_R2)],
            region + sf_id ~ dataset, value.var = c("rmse", "r2"))
cv[, `:=`(pct_era5_vs_narr = 100 * (rmse_era5 / rmse_narr - 1), pct_era5_vs_merra2 = 100 * (rmse_era5 / rmse_merra2 - 1),
          pct_narr_vs_merra2 = 100 * (rmse_narr / rmse_merra2 - 1))]
dm <- fread(file.path(TABLE_DIR, "dm_tests_all.csv"))[model == "weather" & comparison == "era5_vs_narr", .(region, sf_id = BA, dm_era5_narr = test_stat)]
co <- fread(file.path(TABLE_DIR, "coarsening_experiment_full.csv"))[, .(region, sf_id = BA, coarse3x_r2_loss = R2_era5 - R2_coarse3x,
                                                                      coarse5x_r2_loss = R2_era5 - R2_coarse5x,
                                                                      coarse3x_rmse_pct = 100 * (RMSE_coarse3x / RMSE_era5 - 1))]
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
dem <- rbindlist(lapply(names(ALL_DATA), function(reg) {
  d <- ALL_DATA[[reg]]$era5
  if (!"sf_id" %in% names(d)) d[, sf_id := 1L]
  out <- d[, .(mean_demand_mw = mean(demand)), by = .(sf_id = as.integer(sf_id))]
  out[, region := reg]
  out
}))
dt <- Reduce(function(a, b) merge(a, b, by = c("region", "sf_id"), all.x = TRUE), list(terrain, cv, dm, co, dem))
stopifnot(nrow(dt) == 31, !anyNA(dt$pct_era5_vs_narr))
dt[, log_area := log(area_km2)]
dt[, log_demand := log(mean_demand_mw)]
setorder(dt, region, sf_id)
fwrite(dt, file.path(TABLE_DIR, "terrain_by_ba.csv"))

cat("\nTerrain measures by region (population-weighted; metres):\n")
print(dt[, .(bas = .N, elev_sd_pw = round(mean(elev_sd_pw)), relief_0p3_pw = round(mean(relief_0p3_pw)),
             relief_0p3_min = round(min(relief_0p3_pw)), relief_0p3_max = round(max(relief_0p3_pw)),
             area_km2 = round(mean(area_km2)), pct_E_vs_N = round(mean(pct_era5_vs_narr), 1)), by = region])
cat("\nWestern BAs, sorted by ERA5-Land vs NARR RMSE difference (negative = ERA5-Land better):\n")
print(dt[region == "west", .(sf_id, pct_era5_vs_narr = round(pct_era5_vs_narr, 1), dm = round(dm_era5_narr, 2),
                             relief_0p3_pw = round(relief_0p3_pw), elev_sd_pw = round(elev_sd_pw), elev_mean_pw = round(elev_mean_pw),
                             area_km2 = round(area_km2), coarse3x_r2_loss = round(coarse3x_r2_loss, 4))][order(pct_era5_vs_narr)])

# --- Correlations and regressions ---
outcomes <- c("pct_era5_vs_narr", "dm_era5_narr", "pct_era5_vs_merra2", "coarse3x_r2_loss", "coarse5x_r2_loss")
predictors <- c("relief_0p3_pw", "relief_0p1_pw", "relief_0p5_pw", "elev_sd_pw", "elev_sd", "elev_mean_pw", "log_area", "log_demand")
cors <- rbindlist(lapply(c("west", "east", "all"), function(g) {
  d <- if (g == "all") dt else dt[region == g]
  rbindlist(lapply(outcomes, function(y) rbindlist(lapply(predictors, function(x) {
    ct <- suppressWarnings(cor.test(d[[x]], d[[y]], method = "spearman"))
    data.table(sample = g, n = nrow(d), outcome = y, predictor = x, spearman = ct$estimate, p = ct$p.value)
  }))))
}))
fwrite(cors, file.path(TABLE_DIR, "terrain_correlations.csv"))
cat("\nSpearman correlations with the ERA5-Land vs NARR RMSE difference (positive = rougher terrain, smaller ERA5-Land lead):\n")
print(cors[outcome == "pct_era5_vs_narr", .(sample, n, predictor, rho = round(spearman, 2), p = round(p, 3))])
cat("\nSpearman correlations with the 0.3-degree coarsening loss in R2 (positive = coarsening hurts more in rougher terrain):\n")
print(cors[outcome == "coarse3x_r2_loss", .(sample, n, predictor, rho = round(spearman, 2), p = round(p, 3))])

fit_one <- function(d, f, label) {
  m <- lm(f, data = d)
  ct <- coeftest(m, vcov = vcovHC(m, type = "HC3"))
  data.table(sample = label, n = nobs(m), formula = paste(deparse(f), collapse = ""), term = rownames(ct),
             estimate = ct[, 1], se_hc3 = ct[, 2], p_hc3 = ct[, 4], r2 = summary(m)$r.squared, adj_r2 = summary(m)$adj.r.squared)
}
specs <- list(
  pct_era5_vs_narr ~ relief_0p3_pw,
  pct_era5_vs_narr ~ relief_0p3_pw + log_area,
  pct_era5_vs_narr ~ elev_sd_pw + log_area,
  pct_era5_vs_narr ~ relief_0p3_pw + log_demand,
  dm_era5_narr ~ relief_0p3_pw + log_area,
  coarse3x_r2_loss ~ relief_0p3_pw,
  coarse3x_r2_loss ~ relief_0p3_pw + log_area)
regs <- rbind(
  rbindlist(lapply(specs, function(f) fit_one(dt[region == "west"], f, "west"))),
  rbindlist(lapply(specs, function(f) fit_one(dt[region == "east"], f, "east"))),
  # pooled East and West with a region effect; ERCOT (one observation) would have a hat value of 1
  rbindlist(lapply(specs, function(f) fit_one(dt[region != "ercot"], update(f, . ~ . + region), "east+west (region effect)"))))
fwrite(regs, file.path(TABLE_DIR, "terrain_regressions.csv"))
cat("\nRegressions (HC3 standard errors):\n")
print(regs[term != "(Intercept)" & !grepl("^region", term),
           .(sample, n, formula, term, estimate = signif(estimate, 3), se = signif(se_hc3, 3), p = round(p_hc3, 3), adj_r2 = round(adj_r2, 2))])
cat("\nTerrain regression complete. Results saved to output/tables/\n")
