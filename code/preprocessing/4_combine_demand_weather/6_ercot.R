# 6. Ercot with all datasets
# May 19, 2022
# combine ercot demand and weather from different datasets
# compare r2 for all datasets
# cal flexload for all datasets

rm(list = ls())

library(tidyverse)
library(data.table)
library(lubridate)
library(splines)
library(foreach)
library(doParallel)
library(ggplot2)
library(gridExtra)

setwd("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject")

# load climate weather data 
wdh_clim.dt1 <- readRDS("Sisi/MERRA2/wdh_clim.RDS")
wdh_clim.dt2 <- readRDS("Sisi/ERA5/wdh_clim.RDS")
wdh_clim.dt3 <- readRDS("Sisi/ERA5/wdh_clim_narr.RDS")
# load demand data for ercot
demand_ercot <- readRDS("Sisi/detz_ercot_new.RDS")

# data cleaning
colnames(demand_ercot)[2:3] <- c("demand", "sf_id")
de_ercot <- demand_ercot %>% 
  dplyr::select("sf_id", "date_time", "demand", "tzname", "newtz") %>% 
  mutate(weekday = weekdays(newtz)) %>% 
  rename(date_time_ntz = newtz) %>% 
  mutate(year = year(date_time_ntz)) %>% 
  mutate(month = month(date_time_ntz)) %>% 
  mutate(day = day(date_time_ntz)) %>% 
  mutate(yday = yday(date_time_ntz)) %>% 
  mutate(hour = as.numeric(substr(as.character(date_time_ntz), 12,13))) %>% 
  mutate(weekdaynum = as.integer(car::recode(weekday,
    "'Monday'='1';'Tuesday'='2';'Wednesday'='3';'Thursday'='4';
    'Friday'='5';'Saturday'='6';'Sunday'='7'"))) %>% 
  filter(year > 2015 & year < 2019) %>% 
  mutate(trend1 = 1:length(date_time_ntz)) %>% 
  mutate(yhour = (yday-1)*24 + hour) 

dercot_dt <- data.table(de_ercot)
dercot_dt$trend <- dercot_dt$year - 2015 # add yearly trend to the data set

summary(dercot_dt)

# combine with weather data (no climate case)
wdh_clim1 <- wdh_clim.dt1[sf == 'm.t'] # select only ercot
wdh_clim2 <- wdh_clim.dt2[sf == 'm.t'] # select only ercot
wdh_clim3 <- wdh_clim.dt3[sf == 'm.t'] # select only ercot

DW.combo <- function(demand, weather){
  # demand data for ercot
  # weather data from different datasets
  DWercot <- demand %>% 
    left_join(weather, by = c("date_time")) %>% 
    mutate(datentz = format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), 
                            format = "%Y-%m-%d")) 
  DWercot <- data.table(DWercot)
  DWercot <- DWercot[complete.cases(DWercot[, 'temp'])] 
  return(DWercot)
}

DW1 <- DW.combo(dercot_dt, wdh_clim1)
DW2 <- DW.combo(dercot_dt, wdh_clim2)
DW3 <- DW.combo(dercot_dt, wdh_clim3)

saveRDS(DW1, "Sisi/MERRA2/DWercot_merra2.RDS")
saveRDS(DW2, "Sisi/MERRA2/DWercot_era5.RDS")
saveRDS(DW3, "Sisi/MERRA2/DWercot_narr.RDS")

#####################################
#### compare R2 for all datasets ####
#####################################

DW_merra2 <- readRDS("Sisi/MERRA2/DWercot_merra2.RDS")
DW_era5 <- readRDS("Sisi/MERRA2/DWercot_era5.RDS")
DW_narr <- readRDS("Sisi/MERRA2/DWercot_narr.RDS")

DW_merra2 <- data.table(DW_merra2)
DW_era5 <- data.table(DW_era5)
DW_narr <- data.table(DW_narr)

hour_df <- 5
yhour_df <- 5

#================================================#
# function to calc adj r2 for ercot
adj.r2 <- function(demanddata){
  # demanddata: ercot data for narr or era5 or merra2
  
  weather_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
                  + cdh_18 + hdh_18, 
                  data = demanddata)
  clim_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
               + cdh_18 + hdh_18 + climH + climC, 
               data = demanddata)
  base_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum), 
                  data = demanddata)
  adjr2_b <- summary(base_m)$adj.r.squared
  adjr2_w <- summary(weather_m)$adj.r.squared
  adjr2_c <- summary(clim_m)$adj.r.squared
  adjr2 <- cbind(adjr2_b, adjr2_w, adjr2_c)
  # calc RMSE for both models
  p_b <- predict(base_m, demanddata)
  p_w <- predict(weather_m, demanddata)
  p_c <- predict(clim_m, demanddata)
  res_b <- log(demanddata$demand) - p_b
  res_w <- log(demanddata$demand) - p_w
  res_c <- log(demanddata$demand) - p_c
  RMSE_b <- sqrt(mean(res_b^2))
  RMSE_w <- sqrt(mean(res_w^2))
  RMSE_c <- sqrt(mean(res_c^2))
  rmse <- cbind(RMSE_b, RMSE_w, RMSE_c)
  
  adjr2 <- data.frame(adjr2)
  colnames(adjr2) <- c("Baseline Model", "Weather Model", "Climate Model")
  rmse <- data.frame(rmse)
  colnames(rmse) <- c("Baseline Model", "Weather Model", "Climate Model")
  return(rbind(adjr2, rmse))
}

#================================================#

# run r2 function for all the data - first row R2, second row rmse
r2merra2 <- adj.r2(DW_merra2)   # 0.9293259     0.9317283
r2era5 <- adj.r2(DW_era5)       # 0.9509667     0.9526758
r2narr <- adj.r2(DW_narr)       # 0.9358235     0.9361185

# organize data for aggregation
r2merra2$dataset <- 'merra2'
r2era5$dataset <- 'era5'
r2narr$dataset <- 'narr'
r2_ercot <- rbind(r2merra2, r2era5, r2narr)
r2_ercot$measure <- c('R2', 'RMSE', 'R2', 'RMSE', 'R2', 'RMSE')
saveRDS(r2_ercot, 'Sisi/MERRA2/r2_ercot.RDS')

# organize data for R2 comparison plot - same format as east BAs
ercot_all <- cbind(r2merra2, r2era5[, 2:3], r2narr[, 2:3])
ercot_all_1row <- cbind(ercot_all[1,], ercot_all[2,])
colnames(ercot_all_1row) <- c("baseline", "merra2 weather", "merra2 climate", "era5 weather", "era5 climate", "narr weather", "narr climate", "baseline_rmse", "merra2_w_rmse", "merra2_c_rmse", "era5_w_rmse", "era5_c_rmse", "narr_w_rmse", "narr_c_rmse")
saveRDS(ercot_all_1row, 'Sisi/MERRA2/r2_ercot_vis.RDS')
# read east BA r2 data to combine with ercot
r2_all <- readRDS("Sisi/MERRA2/r2_all.RDS")
r2_e <- r2_all$`r2 east`
r2_ee <- rbind(r2_e, ercot_all_1row)
r2_ee <- data.table(r2_ee)
r2_ee[, diff_w_era5 := `era5 weather`- `narr weather`]
r2_ee[, diff_c_era5 := `era5 climate` - `narr climate`]
r2_ee[, diff_w_merra2 := `merra2 weather`- `narr weather`]
r2_ee[, diff_c_merra2 := `merra2 climate` - `narr climate`]
r2_ee[, diff_w_rest := `era5 weather` - `merra2 weather`]
r2_ee[, diff_c_rest := `era5 climate` - `merra2 climate`]
r2_ee[, BA := as.numeric(rownames(r2_ee))]
r2_ee[, diff_w_max := max(abs(diff_w_era5), abs(diff_w_merra2), abs(diff_w_rest)), by = 1:nrow(r2_ee)]
r2_ee[, diff_c_max := max(abs(diff_c_era5), abs(diff_c_merra2), abs(diff_c_rest)), by = 1:nrow(r2_ee)]

saveRDS(r2_ee, "Sisi/MERRA2/r2_e_ercot.RDS")


####################################
### Plot R2 comparison for ercot ###
####################################

r2_ee <- readRDS('Sisi/MERRA2/r2_e_ercot.RDS')

#=======================================#
model.plot3 <- function(r2_e){
  # r2_e: r2 data set for east/west IC
  gg_e_diff <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_w_max)) %>%
    ggplot(aes(x=BA)) +
    geom_bar(aes(y = diff_w_merra2, fill = 'MERRA2'), stat="identity", alpha=.5, width=.5, show.legend = FALSE) +
    geom_bar(aes(y = diff_w_era5, fill = 'ERA5'), stat="identity", alpha=.5, width=.5, show.legend = FALSE) +
    coord_flip() +
    xlab("BA") +
    ylab("Adjusted R-squared") +
    ggtitle("R2 difference (vs. NARR)") +
    # guides(fill=guide_legend(title="Dataset")) + 
    # theme(legend.position = c(0.1,0.2))
    theme_bw()
  
  gg_e <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_w_max)) %>%
    ggplot(aes(x=BA)) +
    geom_linerange(aes(ymin = `narr weather`, ymax = `era5 weather`), color = '#F8766D', size = 2, alpha = 0.5, show.legend = FALSE) +
    geom_linerange(aes(ymin = `merra2 weather`, ymax = `narr weather`), color = '#00BFC4', size = 2, alpha = 0.5, show.legend = FALSE) +
    geom_point(aes(y = `merra2 weather`, color = 'MERRA2'), size = 2) +
    geom_point(aes(y = `narr weather`, color = 'NARR'), size = 2) +
    geom_point(aes(y = `era5 weather`, color = 'ERA5'), size = 2) +
    scale_colour_manual(name="Dateset", values = c("MERRA2"="#00BFC4", "NARR"="grey15", "ERA5" = "#F8766D")) +
    xlab("") +
    ylab("Adjusted R-squared") +
    coord_flip() +
    ggtitle("Weather Model") +
    theme(legend.position = c(0.93,0.8))
  
  ## plots for climate model east IC
  gg_e_diffc <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_c_max)) %>%
    ggplot(aes(x=BA)) +
    geom_bar(aes(y = diff_c_merra2, fill = 'MERRA2'), stat="identity", alpha=.5, width=.5, show.legend = FALSE) +
    geom_bar(aes(y = diff_c_era5, fill = 'ERA5'), stat="identity", alpha=.5, width=.5, show.legend = FALSE) +
    coord_flip() +
    xlab("BA") +
    ylab("Adjusted R-squared") +
    ggtitle("") +
    theme_bw()
  
  gg_ec <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_c_max)) %>%
    ggplot(aes(x=BA)) +
    geom_linerange(aes(ymin = `narr climate`, ymax = `era5 climate`), color = '#F8766D', size = 2, alpha = 0.5, show.legend = FALSE) +
    geom_linerange(aes(ymin = `merra2 climate`, ymax = `narr climate`), color = '#00BFC4', size = 2, alpha = 0.5, show.legend = FALSE) +
    geom_point(aes(y = `merra2 climate`, color = 'MERRA2'), size = 2, show.legend = FALSE) +
    geom_point(aes(y = `narr climate`, color = 'NARR'), size = 2, show.legend = FALSE) +
    geom_point(aes(y = `era5 climate`, color = 'ERA5'), size = 2, show.legend = FALSE) +
    scale_colour_manual(name="Dateset", values = c("MERRA2"="#00BFC4", "NARR"="grey15", "ERA5" = "#F8766D")) +
    xlab("") +
    ylab("Adjusted R-squared") +
    coord_flip() +
    ggtitle("Climate Model") 
  
  return(grid.arrange(gg_e_diff, gg_e, gg_e_diffc, gg_ec, widths = c(1, 3)))
}
#=======================================#

model.plot3(r2_ee)


####################################
###   calc flexload for ercot    ###
####################################

# to do: flexload avg, climate change

DW_merra2 <- readRDS("Sisi/MERRA2/DWercot_merra2.RDS")
DW_era5 <- readRDS("Sisi/MERRA2/DWercot_era5.RDS")
DW_narr <- readRDS("Sisi/MERRA2/DWercot_narr.RDS")

DW_merra2 <- data.table(DW_merra2)
DW_era5 <- data.table(DW_era5)
DW_narr <- data.table(DW_narr)

hour_df <- 5
yhour_df <- 5

#================================================#
# function to calc flex load for each dataset
flexload.wea <- function(DW_dataset, hour_df = 5, yhour_df = 5){
  # weather model prediction for flexload
  # DW_dataset: demand weather data from different weather datasets - ERA5, MERRA2 and NARR
  # return new data set with added flexload 
  
  fit_final <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum) +
                    hdh_18 + cdh_18,
                  data = DW_dataset)
  # calculate flex load for each BA
  DW1_0 <- DW_dataset %>% mutate(hdh_18 = 0) %>% mutate(cdh_18 = 0) 
  logy_hat0 <- predict(fit_final, DW1_0)
  logy_hat1 <- predict(fit_final, DW_dataset)
  # e <- resid(fit_final)
  # mean_e <- mean(exp(e))   # same error term for both yhat and yhat0
  y_hat1 <- exp(logy_hat1)
  y_hat0 <- exp(logy_hat0)
  s <- (y_hat1 - y_hat0)/y_hat1
  DW_dataset$flex <- s
  
  return(DW_dataset)
}
#================================================#

flex_merra2 <- flexload.wea(DW_merra2)
flex_era5 <- flexload.wea(DW_era5)
flex_narr <- flexload.wea(DW_narr)

saveRDS(flex_merra2, "Sisi/MERRA2/flexload_er_merra2.RDS")
saveRDS(flex_era5, "Sisi/MERRA2/flexload_er_era5.RDS")
saveRDS(flex_narr, "Sisi/MERRA2/flexload_er_narr.RDS")




