# 10b_coarsen_merra2_res.R
# Same as 10_coarsening_experiment.R but at MERRA2 resolution (0.5°, factor 5)
# Reuses the same pipeline; run after 10_coarsening_experiment.R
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

library(terra)
library(sf)
library(ncdf4)

cat("=== ERA5-Land Coarsening: MERRA2 resolution (0.5°) ===\n\n")

COARSEN_DIR <- COARSEN5X_DIR   # from 00_setup.R; POP_FILE, SHAPE_FILES and DATA_PATHS likewise

nc_files <- sort(list.files(COARSEN_DIR, pattern = "\\.nc$", full.names = TRUE))
cat(sprintf("Found %d coarsened (5x) monthly NetCDF files\n", length(nc_files)))

# --- Step 1: Shapefiles ---
sf_e15 <- st_read(SHAPE_FILES[["east"]], quiet = TRUE)
sf_w15 <- st_read(SHAPE_FILES[["west"]], quiet = TRUE)
sf_er  <- st_read(SHAPE_FILES[["ercot"]], quiet = TRUE)
vect_e15 <- vect(sf_e15); vect_w15 <- vect(sf_w15); vect_er <- vect(sf_er)

# --- Step 2: Population weights at 0.5° grid ---
r_template <- rast(nc_files[1])
cat(sprintf("  Grid: %d x %d, res = %.2f°\n", ncol(r_template), nrow(r_template),
            mean(abs(res(r_template)))))

pop_raw <- rast(POP_FILE)
pop_agg <- aggregate(pop_raw, fact = 32, fun = "sum", na.rm = TRUE)
pop <- project(pop_agg, r_template[[1]], method = "bilinear")

calc_pop_weights <- function(ba_vect, pop_rast, sf_label) {
  ex <- extract(pop_rast, ba_vect, cells = TRUE, weights = TRUE, exact = TRUE)
  setDT(ex)
  setnames(ex, names(ex), c("poly_id", "pop", "cell", "weight"))
  ex <- ex[!is.na(pop) & pop > 0]
  ba_ids <- as.data.frame(ba_vect)$ID
  ex[, ID := ba_ids[poly_id]]
  ex[, w.pop := pop * weight]
  ex[, w := w.pop / sum(w.pop), by = ID]
  ex[, sf := sf_label]
  ex[, .(sf, ID, cell, w)]
}

pop_e15 <- calc_pop_weights(vect_e15, pop, "e.15")
pop_w15 <- calc_pop_weights(vect_w15, pop, "w.15")
pop_er  <- calc_pop_weights(vect_er, pop, "m.t")
pop.dt <- rbindlist(list(pop_e15, pop_w15, pop_er))
setkey(pop.dt, sf, ID, cell)
pop.cells <- pop.dt[, unique(cell)]
cat(sprintf("  Pop weights: %d unique cells\n", length(pop.cells)))

# --- Step 3: Extract temperature ---
cat("  Extracting temperature...\n")
temp.dt.list <- list()
for (i in seq_along(nc_files)) {
  cat(sprintf("    %s (%d/%d)\n", basename(nc_files[i]), i, length(nc_files)))
  nc <- nc_open(nc_files[i])
  time_var <- ncvar_get(nc, "valid_time")
  time_units <- ncatt_get(nc, "valid_time", "units")$value
  if (grepl("seconds since", time_units)) {
    origin <- as.POSIXct(sub("seconds since ", "", time_units), tz = "UTC")
    times <- origin + time_var
  } else if (grepl("hours since", time_units)) {
    origin <- as.POSIXct(sub("hours since ", "", time_units), tz = "UTC")
    times <- origin + time_var * 3600
  }
  nc_close(nc)

  r <- rast(nc_files[i])
  vals <- terra::extract(r, pop.cells)
  if ("ID" %in% names(vals)) vals$ID <- NULL
  vals_mat <- as.matrix(vals)
  n_cells <- length(pop.cells)
  n_times <- ncol(vals_mat)
  dt <- data.table(
    cell = rep(as.integer(pop.cells), n_times),
    date_time = rep(times[1:n_times], each = n_cells),
    value = as.vector(vals_mat)
  )
  temp.dt.list[[i]] <- dt[!is.na(value)]
}

temp.dt <- rbindlist(temp.dt.list)
rm(temp.dt.list); gc()
setkey(temp.dt, cell, date_time)
cat(sprintf("  Total obs: %s\n", format(nrow(temp.dt), big.mark = ",")))

# CDH/HDH
temp.dt[, value := value - 273.15]
temp.dt[, cdh_18 := pmax(value - 18, 0)]
temp.dt[, hdh_18 := pmax(18 - value, 0)]

# Climate norms
clima_avg <- temp.dt[, .(climH = mean(hdh_18), climC = mean(cdh_18)), by = cell]
setkey(clima_avg, cell)
temp.dt <- temp.dt[clima_avg, on = "cell"]
temp.dt[, climH_H := climH * hdh_18]
temp.dt[, climC_C := climC * cdh_18]

# --- Step 4: Pop-weighted aggregation ---
cat("  Aggregating to BA level...\n")
pop.dt.split <- split(pop.dt, by = c("sf", "ID"), drop = TRUE)
invisible(lapply(pop.dt.split, function(dt) setkey(dt, cell)))
setkey(temp.dt, cell)

calc.wdh <- function(ba.pop.dt, full.temp.dt) {
  ba.temp <- full.temp.dt[ba.pop.dt, nomatch = 0]
  setkey(ba.temp, date_time)
  # Weights rescaled over the cells with data (ERA5-Land has no value over open water)
  ba.temp[, .(temp = sum(value*w) / sum(w), hdh_18 = sum(hdh_18*w) / sum(w), cdh_18 = sum(cdh_18*w) / sum(w),
              climH = sum(climH_H*w) / sum(w), climC = sum(climC_C*w) / sum(w)), by = .(sf, ID, date_time)]
}

wdh.dt <- rbindlist(lapply(pop.dt.split, calc.wdh, full.temp.dt = temp.dt))
wdh.dt[, ID := as.integer(ID)]
setkey(wdh.dt, sf, ID, date_time)
rm(temp.dt, pop.dt.split); gc()

# --- Step 5: Merge demand, build DW ---
demand_e15 <- readRDS(DATA_PATHS$demand_east)
demand_w15 <- readRDS(DATA_PATHS$demand_west)
demand_w15 <- set_local_time(as.data.table(demand_w15), 1, "America/Denver")   # El Paso: Mountain time, as in 01_load_data.R

build_DW <- function(demand_dt, wdh_dt, sf_label) {
  wdh_sub <- wdh_dt[sf == sf_label]
  DW <- merge(demand_dt, wdh_sub, by.x = c("date_time","sf_id"), by.y = c("date_time","ID"), all.x = FALSE)
  DW <- DW[year > 2015 & year < 2019]
  DW[, trend1 := 1:.N, by = "sf_id"]
  DW[, yhour := (yday - 1) * 24 + hour]
  DW[, datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d %H:%M:%S", tz="")), format="%Y-%m-%d")]
  DW[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d", tz="")), format="%Y-%m-%d")]
  cols <- c("sf_id","date_time","demand","date_time_ntz","year","month","day","yday","hour",
            "weekdaynum","trend","temp","hdh_18","cdh_18","climH","climC","datentz","trend1","yhour")
  cols <- intersect(cols, names(DW))
  DW <- DW[complete.cases(DW[, ..cols])]
  DW[, ..cols]
}

DWe15_5x <- build_DW(demand_e15, wdh.dt, "e.15")
DWw15_5x <- build_DW(demand_w15, wdh.dt, "w.15")

# ERCOT
DWer_existing <- readRDS(DATA_PATHS$ercot_era5)
ercot_demand <- DWer_existing[, .(sf_id, date_time, demand, tzname, date_time_ntz,
                                   weekday, year, month, day, yday, hour, weekdaynum, trend)]
wdh_ercot <- wdh.dt[sf == "m.t"]
wdh_ercot[, ID := 1L]
DWer_5x <- merge(ercot_demand, wdh_ercot, by.x=c("date_time","sf_id"), by.y=c("date_time","ID"), all.x=FALSE)
DWer_5x <- DWer_5x[year > 2015 & year < 2019]
if (nrow(DWer_5x) > 0) {
  DWer_5x[, trend1 := 1:.N, by = "sf_id"]
  DWer_5x[, yhour := (yday - 1) * 24 + hour]
  DWer_5x[, datentz := format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), format="%Y-%m-%d")]
  DWer_5x <- DWer_5x[complete.cases(DWer_5x[, .(demand, temp, hdh_18, cdh_18)])]
}

cat(sprintf("  East: %d rows, West: %d rows, ERCOT: %d rows\n",
            nrow(DWe15_5x), nrow(DWw15_5x), nrow(DWer_5x)))

saveRDS(DWe15_5x, file.path(OUT_DIR, "DWe15_era5_coarse5x.RDS"))
saveRDS(DWw15_5x, file.path(OUT_DIR, "DWw15_era5_coarse5x.RDS"))
saveRDS(DWer_5x, file.path(OUT_DIR, "DWercot_era5_coarse5x.RDS"))

# --- Step 6: CV comparison ---
cat("\n--- Running demand model comparison ---\n")
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

align_to <- function(coarse_dt, aligned_dt) {
  result <- list()
  for (i in unique(aligned_dt$sf_id)) {
    hrs <- aligned_dt[sf_id == i, date_time]
    result[[i]] <- coarse_dt[sf_id == i & date_time %in% hrs]
  }
  rbindlist(result)
}

# Fold-averaged metric: matches cv_r2_one_ba() in functions.R
cv_r2_ba <- function(dt, formula, years = 2016:2018) {
  n_folds <- length(years)
  r2_folds <- rmse_folds <- numeric(n_folds)
  valid <- 0
  for (k in seq_along(years)) {
    train <- dt[year != years[k]]; test <- dt[year == years[k]]
    if (nrow(train)==0 || nrow(test)==0) next
    valid <- valid + 1
    fit <- lm(formula, data=train)
    actual <- log(test$demand); pred <- predict(fit, test)
    residuals <- actual - pred
    ss_res <- sum(residuals^2); ss_tot <- sum((actual - mean(actual))^2)
    r2_folds[valid] <- 1 - ss_res/ss_tot
    rmse_folds[valid] <- sqrt(mean(residuals^2))
  }
  if (valid==0) return(list(R2=NA, RMSE=NA))
  list(R2 = mean(r2_folds[1:valid]), RMSE = mean(rmse_folds[1:valid]))
}

DWe15_5x_a <- align_to(DWe15_5x, ALL_DATA$east$era5)
DWw15_5x_a <- align_to(DWw15_5x, ALL_DATA$west$era5)

# Load terra-pipeline native ERA5-Land from 10c (same pipeline as coarsened arms)
cat("  Loading terra-pipeline native ERA5-Land from 10c...\n")
DWe15_native <- readRDS(file.path(OUT_DIR, "DWe15_era5_native_control.RDS"))
DWw15_native <- readRDS(file.path(OUT_DIR, "DWw15_era5_native_control.RDS"))
DWer_native  <- readRDS(file.path(OUT_DIR, "DWercot_era5_native_control.RDS"))
DWe15_nat_a <- align_to(DWe15_native, ALL_DATA$east$era5)
DWw15_nat_a <- align_to(DWw15_native, ALL_DATA$west$era5)

# Also load 3x results for combined table
res_3x <- readRDS(file.path(OUT_DIR, "coarsening_results.RDS"))

results_5x <- data.frame()
for (reg in c("east", "west")) {
  coarse_data <- if (reg == "east") DWe15_5x_a else DWw15_5x_a
  native_data <- if (reg == "east") DWe15_nat_a else DWw15_nat_a
  for (i in 1:N_BA) {
    ba_era5 <- native_data[sf_id == i]; r_e <- cv_r2_ba(ba_era5, WEATHER_FORMULA)
    ba_narr <- ALL_DATA[[reg]][["narr"]][sf_id == i]; r_n <- cv_r2_ba(ba_narr, WEATHER_FORMULA)
    ba_merra2 <- ALL_DATA[[reg]][["merra2"]][sf_id == i]; r_m <- cv_r2_ba(ba_merra2, WEATHER_FORMULA)
    ba_c3 <- res_3x[res_3x$region == reg & res_3x$BA == i, ]
    ba_c5 <- coarse_data[sf_id == i]; r_c5 <- cv_r2_ba(ba_c5, WEATHER_FORMULA)
    cat(sprintf("  %s BA%d: ERA5=%.4f, C3x=%.4f, C5x=%.4f, NARR=%.4f, MERRA2=%.4f\n",
                reg, i, r_e$R2, ba_c3$R2_era5_coarse, r_c5$R2, r_n$R2, r_m$R2))
    results_5x <- rbind(results_5x, data.frame(
      region=reg, BA=i, R2_era5=r_e$R2, R2_coarse3x=ba_c3$R2_era5_coarse,
      R2_coarse5x=r_c5$R2, R2_narr=r_n$R2, R2_merra2=r_m$R2,
      RMSE_era5=r_e$RMSE, RMSE_coarse3x=ba_c3$RMSE_era5_coarse,
      RMSE_coarse5x=r_c5$RMSE, RMSE_narr=r_n$RMSE, RMSE_merra2=r_m$RMSE,
      stringsAsFactors=FALSE))
  }
}

# ERCOT
ba_narr_er <- ALL_DATA$ercot$narr; if (!"sf_id" %in% names(ba_narr_er)) ba_narr_er[, sf_id := 1]
ba_m2_er <- ALL_DATA$ercot$merra2; if (!"sf_id" %in% names(ba_m2_er)) ba_m2_er[, sf_id := 1]
ba_era5_er <- DWer_native; if (!"sf_id" %in% names(ba_era5_er)) ba_era5_er[, sf_id := 1]
aligned_hours_er <- ALL_DATA$ercot$era5[, date_time]
ba_era5_er <- ba_era5_er[date_time %in% aligned_hours_er]
r_e <- cv_r2_ba(ba_era5_er[sf_id==1], WEATHER_FORMULA)
r_n <- cv_r2_ba(ba_narr_er[sf_id==1], WEATHER_FORMULA)
r_m <- cv_r2_ba(ba_m2_er[sf_id==1], WEATHER_FORMULA)
er_c3 <- res_3x[res_3x$region == "ercot", ]
if (!"sf_id" %in% names(DWer_5x)) DWer_5x[, sf_id := 1]
DWer_5x_a <- DWer_5x[date_time %in% aligned_hours_er]
r_c5 <- cv_r2_ba(DWer_5x_a, WEATHER_FORMULA)
cat(sprintf("  ERCOT: ERA5=%.4f, C3x=%.4f, C5x=%.4f, NARR=%.4f, MERRA2=%.4f\n",
            r_e$R2, er_c3$R2_era5_coarse, r_c5$R2, r_n$R2, r_m$R2))
results_5x <- rbind(results_5x, data.frame(
  region="ercot", BA=1, R2_era5=r_e$R2, R2_coarse3x=er_c3$R2_era5_coarse,
  R2_coarse5x=r_c5$R2, R2_narr=r_n$R2, R2_merra2=r_m$R2,
  RMSE_era5=r_e$RMSE, RMSE_coarse3x=er_c3$RMSE_era5_coarse,
  RMSE_coarse5x=r_c5$RMSE, RMSE_narr=r_n$RMSE, RMSE_merra2=r_m$RMSE,
  stringsAsFactors=FALSE))

# --- Summary ---
cat("\n=== FULL COARSENING RESULTS ===\n\n")
cat("Average held-out R² by dataset:\n")
cat(sprintf("  %-20s %8s %8s %8s %8s %8s\n", "Region", "ERA5", "C-3x", "C-5x", "NARR", "MERRA2"))
for (reg in c("east", "west", "ercot")) {
  r <- results_5x[results_5x$region == reg, ]
  cat(sprintf("  %-20s %8.4f %8.4f %8.4f %8.4f %8.4f\n", toupper(reg),
              mean(r$R2_era5), mean(r$R2_coarse3x), mean(r$R2_coarse5x),
              mean(r$R2_narr), mean(r$R2_merra2)))
}

cat("\nCoarsening effect (native minus coarsened R²):\n")
for (reg in c("east", "west")) {
  r <- results_5x[results_5x$region == reg, ]
  loss_3x  <- mean(r$R2_era5 - r$R2_coarse3x)
  loss_5x  <- mean(r$R2_era5 - r$R2_coarse5x)
  cat(sprintf("  %s: native−C3x = %+.5f, native−C5x = %+.5f\n",
              toupper(reg), loss_3x, loss_5x))
}

saveRDS(results_5x, file.path(OUT_DIR, "coarsening_results_full.RDS"))
fwrite(results_5x, file.path(TABLE_DIR, "coarsening_experiment_full.csv"))
cat(sprintf("\nSaved to %s\n", file.path(TABLE_DIR, "coarsening_experiment_full.csv")))

# ============================================================
# Generate LaTeX table: table_coarsening_summary.tex
# ============================================================
cat("\n--- Generating table_coarsening_summary.tex ---\n")

# Compute regional averages and BA-level stats
avg <- function(reg, col) mean(results_5x[results_5x$region == reg, col], na.rm = TRUE)
fmt_r2 <- function(x) sprintf("%.4f", x)
fmt_dr2 <- function(x) sprintf("$%+.5f$", x)   # math mode, so negatives get a minus sign

# BA win counts
c3x_vs_narr <- function(reg) {
  r <- results_5x[results_5x$region == reg, ]
  sprintf("%d/%d", sum(r$R2_coarse3x > r$R2_narr), nrow(r))
}
c5x_vs_m2 <- function(reg) {
  r <- results_5x[results_5x$region == reg, ]
  sprintf("%d/%d", sum(r$R2_coarse5x > r$R2_merra2), nrow(r))
}

# Signed delta R2 (native - coarsened) and BA-level range
delta_stats <- function(reg, coarse_col) {
  r <- results_5x[results_5x$region == reg, ]
  d <- r$R2_era5 - r[[coarse_col]]
  list(mean = mean(d), min = min(d), max = max(d),
       n_pos = sum(d > 0), n = nrow(r))
}

# Format delta with range
fmt_delta_row <- function(reg, coarse_col) {
  s <- delta_stats(reg, coarse_col)
  sprintf("%s~[%s,~%s]", fmt_dr2(s$mean), fmt_dr2(s$min), fmt_dr2(s$max))
}

tex_lines <- c(
  "\\begin{table}[htbp]",
  "\\centering",
  paste0("\\caption{Output-grid coarsening sensitivity (Weather Model, leave-one-year-out, fold-averaged). ",
         "ERA5-C3x and ERA5-C5x block-average the 0.1$^\\circ$ ERA5-Land output to 0.3$^\\circ$ and 0.5$^\\circ$, respectively. ",
         "All three ERA5-Land arms use the same source data and extraction code.}"),
  "\\label{tab:coarsening}",
  "\\footnotesize",
  "\\begin{tabular}{lccc}",
  "\\toprule",
  "Dataset & East & West & ERCOT \\\\",
  "\\midrule",
  "\\multicolumn{4}{l}{\\textit{Average out-of-sample $R^2$}} \\\\",
  sprintf("ERA5-Land (0.1$^\\circ$) & %s & %s & %s \\\\",
    fmt_r2(avg("east","R2_era5")), fmt_r2(avg("west","R2_era5")), fmt_r2(avg("ercot","R2_era5"))),
  sprintf("ERA5-C3x (0.3$^\\circ$) & %s & %s & %s \\\\",
    fmt_r2(avg("east","R2_coarse3x")), fmt_r2(avg("west","R2_coarse3x")), fmt_r2(avg("ercot","R2_coarse3x"))),
  sprintf("ERA5-C5x (0.5$^\\circ$) & %s & %s & %s \\\\",
    fmt_r2(avg("east","R2_coarse5x")), fmt_r2(avg("west","R2_coarse5x")), fmt_r2(avg("ercot","R2_coarse5x"))),
  sprintf("NARR ($\\sim$32~km) & %s & %s & %s \\\\",
    fmt_r2(avg("east","R2_narr")), fmt_r2(avg("west","R2_narr")), fmt_r2(avg("ercot","R2_narr"))),
  sprintf("MERRA2 ($\\sim$50~km) & %s & %s & %s \\\\",
    fmt_r2(avg("east","R2_merra2")), fmt_r2(avg("west","R2_merra2")), fmt_r2(avg("ercot","R2_merra2"))),
  "\\midrule",
  "\\multicolumn{4}{l}{\\textit{Coarsening effect: mean $\\Delta R^2$ (native $-$ coarsened) [min, max]}} \\\\",
  sprintf("C3x & %s & %s & %s \\\\",
    fmt_delta_row("east","R2_coarse3x"), fmt_delta_row("west","R2_coarse3x"), fmt_dr2(delta_stats("ercot","R2_coarse3x")$mean)),
  sprintf("C5x & %s & %s & %s \\\\",
    fmt_delta_row("east","R2_coarse5x"), fmt_delta_row("west","R2_coarse5x"), fmt_dr2(delta_stats("ercot","R2_coarse5x")$mean)),
  "\\midrule",
  "\\multicolumn{4}{l}{\\textit{BAs where coarsened ERA5-Land outperforms}} \\\\",
  sprintf("C3x vs.\\ NARR & %s & %s & %s \\\\", c3x_vs_narr("east"), c3x_vs_narr("west"), c3x_vs_narr("ercot")),
  sprintf("C5x vs.\\ MERRA2 & %s & %s & %s \\\\", c5x_vs_m2("east"), c5x_vs_m2("west"), c5x_vs_m2("ercot")),
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}"
)

writeLines(tex_lines, file.path(TABLE_DIR, "table_coarsening_summary.tex"))
cat(sprintf("  Saved table_coarsening_summary.tex\n"))
