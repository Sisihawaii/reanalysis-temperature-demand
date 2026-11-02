# functions.R
# Shared utility functions for Chapter 3 publication analysis
# Source this file after 00_setup.R
# ============================================================

# --- R-squared and RMSE calculation ---

# Out-of-sample RMSE and predictive R2 for log-demand models
# R2 = 1 - SS_res/SS_tot (predictive, not squared correlation)
RMSE_R2_log_v1 <- function(model, testdata) {
  actual <- log(testdata$demand)
  pred <- predict(model, testdata)
  residuals <- actual - pred
  RMSE_p <- sqrt(mean(residuals^2))
  SS_res <- sum(residuals^2)
  SS_tot <- sum((actual - mean(actual))^2)
  R2_p <- 1 - SS_res / SS_tot
  return(c(RMSE = RMSE_p, R2 = R2_p))
}

# In-sample adjusted R2 and RMSE for all BAs in a dataset
calc_insample_r2 <- function(demanddata, n_ba = 15) {
  # demanddata: data.table with sf_id, demand, and all model variables
  # Returns list of two data.frames: adjr2 and rmse, each with 3 columns
  #   (Baseline, Weather, Climate models)

  adjr2 <- matrix(NA, n_ba, 3)
  rmse  <- matrix(NA, n_ba, 3)

  for (i in 1:n_ba) {
    DW_i <- demanddata[sf_id == i, ]

    base_m    <- lm(BASELINE_FORMULA, data = DW_i)
    weather_m <- lm(WEATHER_FORMULA,  data = DW_i)
    clim_m    <- lm(CLIMATE_FORMULA,  data = DW_i)

    adjr2[i, ] <- c(summary(base_m)$adj.r.squared,
                     summary(weather_m)$adj.r.squared,
                     summary(clim_m)$adj.r.squared)

    rmse[i, ] <- c(sqrt(mean(resid(base_m)^2)),
                   sqrt(mean(resid(weather_m)^2)),
                   sqrt(mean(resid(clim_m)^2)))
  }

  adjr2 <- data.frame(adjr2)
  rmse  <- data.frame(rmse)
  colnames(adjr2) <- c("Baseline", "Weather", "Climate")
  colnames(rmse)  <- c("Baseline", "Weather", "Climate")

  return(list(adjr2 = adjr2, rmse = rmse))
}

# Cross-validated R2 and RMSE for one BA
cv_r2_one_ba <- function(ba_data, formula, years = 2016:2018) {
  # Leave-one-year-out cross-validation
  # Returns: vector of c(mean_train_R2, mean_test_RMSE, mean_test_R2)

  n_folds <- length(years)
  results <- matrix(NA, n_folds, 3)
  colnames(results) <- c("train_R2", "test_RMSE", "test_R2")

  for (k in seq_along(years)) {
    train <- ba_data[year != years[k], ]
    test  <- ba_data[year == years[k], ]

    fit <- lm(formula, data = train)

    results[k, "train_R2"] <- summary(fit)$r.squared

    cv_metrics <- RMSE_R2_log_v1(fit, test)
    results[k, "test_RMSE"] <- cv_metrics["RMSE"]
    results[k, "test_R2"]   <- cv_metrics["R2"]
  }

  return(colMeans(results))
}

# Cross-validated R2 for all BAs in a dataset
cv_r2_all_bas <- function(demanddata, n_ba = 15, years = 2016:2018) {
  # Returns a data.frame with n_ba rows and columns for each model's CV metrics

  weather_cv <- matrix(NA, n_ba, 3)
  climate_cv <- matrix(NA, n_ba, 3)
  colnames(weather_cv) <- c("train_R2", "test_RMSE", "test_R2")
  colnames(climate_cv) <- c("train_R2", "test_RMSE", "test_R2")

  for (i in 1:n_ba) {
    ba_data <- demanddata[sf_id == i, ]
    weather_cv[i, ] <- cv_r2_one_ba(ba_data, WEATHER_FORMULA, years)
    climate_cv[i, ] <- cv_r2_one_ba(ba_data, CLIMATE_FORMULA, years)
  }

  result <- data.frame(
    BA = 1:n_ba,
    weather_train_R2  = weather_cv[, "train_R2"],
    weather_test_RMSE = weather_cv[, "test_RMSE"],
    weather_test_R2   = weather_cv[, "test_R2"],
    climate_train_R2  = climate_cv[, "train_R2"],
    climate_test_RMSE = climate_cv[, "test_RMSE"],
    climate_test_R2   = climate_cv[, "test_R2"]
  )

  return(result)
}

# --- Diebold-Mariano Test ---

# Compute Diebold-Mariano test comparing two sets of forecast residuals
# Uses squared-error loss and Newey-West HAC standard errors
dm_test <- function(resid1, resid2, h = 1) {
  # resid1, resid2: vectors of forecast residuals (same length)
  # h: forecast horizon (for HAC bandwidth)
  # Returns: list with test_stat, p_value, mean_loss_diff

  d <- resid1^2 - resid2^2  # loss differential (squared error)
  n <- length(d)
  d_bar <- mean(d)

  # Newey-West variance estimate
  max_lag <- floor(n^(1/3))  # bandwidth
  gamma_0 <- var(d) * (n - 1) / n

  gamma_sum <- 0
  for (j in 1:max_lag) {
    w_j <- 1 - j / (max_lag + 1)  # Bartlett kernel
    gamma_j <- sum((d[1:(n-j)] - d_bar) * (d[(1+j):n] - d_bar)) / n
    gamma_sum <- gamma_sum + 2 * w_j * gamma_j
  }

  var_d <- (gamma_0 + gamma_sum) / n

  if (var_d <= 0) {
    return(list(test_stat = NA, p_value = NA, mean_loss_diff = d_bar))
  }

  test_stat <- d_bar / sqrt(var_d)
  p_value <- 2 * pnorm(-abs(test_stat))  # two-sided

  return(list(
    test_stat = test_stat,
    p_value = p_value,
    mean_loss_diff = d_bar
  ))
}

# Run DM test comparing two datasets for one BA
dm_test_ba <- function(ba_data_1, ba_data_2, formula, years = 2016:2018) {
  # Computes out-of-sample forecast errors for both datasets and runs DM test
  # ba_data_1: data for dataset 1 (e.g., ERA5)
  # ba_data_2: data for dataset 2 (e.g., NARR)
  # Returns DM test result (positive test_stat means dataset 2 is better)

  resid_1 <- numeric(0)
  resid_2 <- numeric(0)

  for (yr in years) {
    train_1 <- ba_data_1[year != yr, ]
    test_1  <- ba_data_1[year == yr, ]
    train_2 <- ba_data_2[year != yr, ]
    test_2  <- ba_data_2[year == yr, ]

    fit_1 <- lm(formula, data = train_1)
    fit_2 <- lm(formula, data = train_2)

    pred_1 <- predict(fit_1, test_1)
    pred_2 <- predict(fit_2, test_2)

    resid_1 <- c(resid_1, log(test_1$demand) - pred_1)
    resid_2 <- c(resid_2, log(test_2$demand) - pred_2)
  }

  return(dm_test(resid_1, resid_2))
}

# --- Seasonal subsetting ---

# Get season label for a month
get_season <- function(month) {
  case_when(
    month %in% c(12, 1, 2)  ~ "Winter",
    month %in% c(3, 4, 5)   ~ "Spring",
    month %in% c(6, 7, 8)   ~ "Summer",
    month %in% c(9, 10, 11)  ~ "Fall"
  )
}

# Compute held-out RMSE by season for one BA (leave-one-year-out)
seasonal_r2 <- function(ba_data, formula, years = 2016:2018) {
  ba_data[, season := get_season(month)]
  seasons <- c("Winter", "Spring", "Summer", "Fall")

  # Get held-out predictions via leave-one-year-out CV
  held_out_pred <- rep(NA_real_, nrow(ba_data))
  for (yr in years) {
    train_idx <- ba_data$year != yr
    test_idx  <- ba_data$year == yr
    fit <- lm(formula, data = ba_data[train_idx, ])
    held_out_pred[test_idx] <- predict(fit, ba_data[test_idx, ])
  }
  actual <- log(ba_data$demand)
  held_out_resid <- actual - held_out_pred

  results <- data.frame(
    season = seasons,
    rmse   = NA_real_,
    n_obs  = NA_integer_,
    stringsAsFactors = FALSE
  )

  for (s in seq_along(seasons)) {
    idx <- ba_data$season == seasons[s]
    results$rmse[s] <- sqrt(mean(held_out_resid[idx]^2))
    results$n_obs[s] <- sum(idx)
  }

  return(results)
}

cat("Functions loaded successfully.\n")
