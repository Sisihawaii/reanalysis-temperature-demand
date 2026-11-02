# combine clean demand data and new weather data - then run the regressions
# 4/14/2022
# cleandemand data from previous work
# weather data from ERA5 - pop weighted avg for each BA each hour (Kaholo)
# Regressions - cv for different models - with selected splines i/o train splines

rm(list = ls())

library(tidyverse)
library(data.table)
library(sp)
library(rgdal)
library(lutz)
library(lubridate)
library(splines)
library(foreach)
library(doParallel)
library(ggplot2)
library(gridExtra)

setwd("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject")

#############################################
### combine with weather data from Kaholo ###
#############################################

# load climate weather data 
wdh_clim.dt <- readRDS("Sisi/ERA5/wdh_clim.RDS")
# load demand data for east 15
demande15 <- readRDS("Sisi/demand15e_new.RDS")
wdh_clim_e15 <- wdh_clim.dt[sf == 'e.15'] # select only the east 15 BAs

DWe15 <- demande15 %>% 
  left_join(wdh_clim_e15, by = c("date_time", "sf_id" = "ID")) %>% 
  dplyr::select(sf_id, date_time, demand, date_time_ntz, year, month, day, yday, hour, 
                weekdaynum, trend, temp, hdh_18, cdh_18, climH, climC) %>% 
  mutate(datentz = format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), 
                          format = "%Y-%m-%d")) %>% 
  filter(year != 2019)  # weather data till 2018 for now

DWe15 <- data.table(DWe15)
DWe15[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d", tz="")), 
                                        format = "%Y-%m-%d")]
summary(DWe15)          # did not remove NA values yet

DWe15_clim <- data.table(DWe15)
DWe15_clim <- DWe15_clim[year > 2015, ]
DWe15_clim[, trend1 := 1:length(date_time_ntz), by = "sf_id"]
DWe15_clim[, yhour := (yday-1)*24 + hour]

DWe15_clim <- DWe15_clim[complete.cases(DWe15_clim[, ])]   # remove 81 NAs from temp
summary(DWe15_clim)
saveRDS(DWe15_clim, "Sisi/ERA5/DWe15_era5.RDS")

##==============================
#### run the same for west IC ##
##==============================

# load climate weather data 
wdh_clim.dt <- readRDS("Sisi/ERA5/wdh_clim.RDS")
# load demand data for east 15
demandw15 <- readRDS("Sisi/demand15w_new.RDS")
wdh_clim_w15 <- wdh_clim.dt[sf == 'w.15'] # select only the west 15 BAs

DWw15 <- demandw15 %>% 
  left_join(wdh_clim_w15, by = c("date_time", "sf_id" = "ID")) %>% 
  dplyr::select(sf_id, date_time, demand, date_time_ntz, year, month, day, yday, hour, 
                weekdaynum, trend, temp, hdh_18, cdh_18, climH, climC) %>% 
  mutate(datentz = format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), 
                          format = "%Y-%m-%d")) %>% 
  filter(year != 2019)  # weather data till 2018 for now

DWw15 <- data.table(DWw15)
DWw15[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d", tz="")), 
                                        format = "%Y-%m-%d")]
summary(DWw15)          # did not remove NA values yet

DWw15_clim <- data.table(DWw15)
DWw15_clim <- DWw15_clim[year > 2015, ]
DWw15_clim[, trend1 := 1:length(date_time_ntz), by = "sf_id"]
DWw15_clim[, yhour := (yday-1)*24 + hour]

DWw15_clim <- DWw15_clim[complete.cases(DWw15_clim[, ])]   # remove 109 NAs from temp
summary(DWw15_clim)
saveRDS(DWw15_clim, "Sisi/ERA5/DWw15_era5.RDS")


#=======================================#
###### run the same for NARR data #######
#=======================================#
# load climate weather data 
wdh_clim.dt <- readRDS("Sisi/ERA5/wdh_clim_narr.RDS")
# load demand data for east 15
demande15 <- readRDS("Sisi/demand15e_new.RDS")
wdh_clim_e15 <- wdh_clim.dt[sf == 'e.15'] # select only the east 15 BAs

DWe15 <- demande15 %>% 
  left_join(wdh_clim_e15, by = c("date_time", "sf_id" = "ID")) %>% 
  dplyr::select(sf_id, date_time, demand, date_time_ntz, year, month, day, yday, hour, 
                weekdaynum, trend, temp, hdh_18, cdh_18, climH, climC) %>% 
  mutate(datentz = format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), 
                          format = "%Y-%m-%d")) %>% 
  filter(year != 2019)  # weather data till 2018 for now

DWe15 <- data.table(DWe15)
DWe15[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d", tz="")), 
                                        format = "%Y-%m-%d")]
summary(DWe15)          # did not remove NA values yet

DWe15_clim <- data.table(DWe15)
DWe15_clim <- DWe15_clim[year > 2015, ]
DWe15_clim[, trend1 := 1:length(date_time_ntz), by = "sf_id"]
DWe15_clim[, yhour := (yday-1)*24 + hour]

DWe15_clim <- DWe15_clim[complete.cases(DWe15_clim[, ])]   # remove 81 NAs from temp
summary(DWe15_clim)
saveRDS(DWe15_clim, "Sisi/ERA5/DWe15_narr.RDS")

##==============================
#### run the same for west IC ##
##==============================
# load climate weather data 
wdh_clim.dt <- readRDS("Sisi/ERA5/wdh_clim_narr.RDS")
# load demand data for east 15
demandw15 <- readRDS("Sisi/demand15w_new.RDS")
wdh_clim_w15 <- wdh_clim.dt[sf == 'w.15'] # select only the west 15 BAs

DWw15 <- demandw15 %>% 
  left_join(wdh_clim_w15, by = c("date_time", "sf_id" = "ID")) %>% 
  dplyr::select(sf_id, date_time, demand, date_time_ntz, year, month, day, yday, hour, 
                weekdaynum, trend, temp, hdh_18, cdh_18, climH, climC) %>% 
  mutate(datentz = format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), 
                          format = "%Y-%m-%d")) %>% 
  filter(year != 2019)  # weather data till 2018 for now

DWw15 <- data.table(DWw15)
DWw15[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d", tz="")), 
                                        format = "%Y-%m-%d")]
summary(DWw15)          # did not remove NA values yet

DWw15_clim <- data.table(DWw15)
DWw15_clim <- DWw15_clim[year > 2015, ]
DWw15_clim[, trend1 := 1:length(date_time_ntz), by = "sf_id"]
DWw15_clim[, yhour := (yday-1)*24 + hour]

DWw15_clim <- DWw15_clim[complete.cases(DWw15_clim[, ])]   # remove 109 NAs from temp
summary(DWw15_clim)
saveRDS(DWw15_clim, "Sisi/ERA5/DWw15_narr.RDS")



#####################
### regressions #####
#####################

# compare different models for BA=1 
# choose a fixed spline
DWe15_clim <- readRDS("Sisi/ERA5/DWe15_era5.RDS")
DWe15_clim <- data.table(DWe15_clim)
DW_rmna <- DWe15_clim[sf_id == 1, ]

hour_df <- 5
yhour_df <- 5

source("Sisi/ERA5/functions.R")

# regression for different models
base_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum), 
             data = DW_rmna)
summary(base_m)
weather_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
             + cdh_18 + hdh_18, 
             data = DW_rmna)
summary(weather_m)   # adjusted r2=0.9065
clim_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
                + cdh_18 + hdh_18 + climH + climC, 
                data = DW_rmna)
summary(clim_m)     # adjusted r2=0.9205

#======================================#
#### compare to NARR weather data  #####
#======================================#
DWe15_clim1 <- readRDS("Sisi/ERA5/DWe15_narr.RDS")
DWe15_clim1 <- data.table(DWe15_clim1)
DW_rmna1 <- DWe15_clim1[sf_id == 1, ]

base_m1 <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum), 
             data = DW_rmna1)
summary(base_m1)
weather_m1 <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
                + cdh_18 + hdh_18, 
                data = DW_rmna1)
summary(weather_m1)   # adjusted r2=0.9037
clim_m1 <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
                 + cdh_18 + hdh_18 + climH + climC, 
                 data = DW_rmna1)
summary(clim_m1)   # adjusted r2=0.9166


###################################
#### 3 fold cv for ba1 east IC ####
###################################
### ERA5 data ###
# weather model cv
itr=3     # total number of fold cv
cores=detectCores()
cl <- makeCluster(cores[1]-2) #not to overload your computer
registerDoParallel(cl)

cv <- matrix(NA, itr, 2)
trainR2 <- matrix(NA, itr, 1)
trainR2_adj <- matrix(NA, itr, 1)
cv_result_w <- foreach(k=1:itr, .combine=rbind, .packages= c("data.table", "splines")) %dopar% { 
  train <- DW_rmna[year!=(2015+k), ]
  test <- DW_rmna[year==(2015+k), ]
  fit_cv <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
               + cdh_18 + hdh_18, 
               data = train)
  trainR2_adj[k,] <- var(exp(predict(fit_cv, train)))/var(train$demand)   # adjust R2 to compare linear case
  trainR2[k,] <- summary(fit_cv)$r.squared
  cv[k,] <- RMSE_R2_log_v1(fit_cv, test)
  c(trainR2[k,], trainR2_adj[k,], cv[k,])
}

#stop cluster
stopCluster(cl)

weather_r2 <- colMeans(cv_result_w)
weather_r2 <- data.frame(weather_r2)
rownames(weather_r2) <- c("R2", "adjR2", "RMSE_test", "R2_test")

# weather_r2
# R2        0.91053898
# adjR2     0.89193034
# RMSE_test 0.08676184
# R2_test   0.89679976

## clim model cv
itr=3     # total number of fold cv
cores=detectCores()
cl <- makeCluster(cores[1]-2) #not to overload your computer
registerDoParallel(cl)

cv <- matrix(NA, itr, 2)
trainR2 <- matrix(NA, itr, 1)
trainR2_adj <- matrix(NA, itr, 1)
cv_result_w <- foreach(k=1:itr, .combine=rbind, .packages= c("data.table", "splines")) %dopar% { 
  train <- DW_rmna[year!=(2015+k), ]
  test <- DW_rmna[year==(2015+k), ]
  fit_cv <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
               + cdh_18 + hdh_18 + climH + climC, 
               data = train)
  trainR2_adj[k,] <- var(exp(predict(fit_cv, train)))/var(train$demand)   # adjust R2 to compare linear case
  trainR2[k,] <- summary(fit_cv)$r.squared
  cv[k,] <- RMSE_R2_log_v1(fit_cv, test)
  c(trainR2[k,], trainR2_adj[k,], cv[k,])
}

#stop cluster
stopCluster(cl)

clim_r2 <- colMeans(cv_result_w)
clim_r2 <- data.frame(clim_r2)
rownames(clim_r2) <- c("R2", "adjR2", "RMSE_test", "R2_test")

# clim_r2
# R2        0.92319340
# adjR2     0.90764197
# RMSE_test 0.07744315
# R2_test   0.91298190


#==========================================================#
### NARR data ###
# weather model cv
itr=3     # total number of fold cv
cores=detectCores()
cl <- makeCluster(cores[1]-2) #not to overload your computer
registerDoParallel(cl)

cv <- matrix(NA, itr, 2)
trainR2 <- matrix(NA, itr, 1)
trainR2_adj <- matrix(NA, itr, 1)
cv_result_w <- foreach(k=1:itr, .combine=rbind, .packages= c("data.table", "splines")) %dopar% { 
  train <- DW_rmna1[year!=(2015+k), ]
  test <- DW_rmna1[year==(2015+k), ]
  fit_cv <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
               + cdh_18 + hdh_18, 
               data = train)
  trainR2_adj[k,] <- var(exp(predict(fit_cv, train)))/var(train$demand)   # adjust R2 to compare linear case
  trainR2[k,] <- summary(fit_cv)$r.squared
  cv[k,] <- RMSE_R2_log_v1(fit_cv, test)
  c(trainR2[k,], trainR2_adj[k,], cv[k,])
}

#stop cluster
stopCluster(cl)

weather_r2_narr <- colMeans(cv_result_w)
weather_r2_narr <- data.frame(weather_r2_narr)
rownames(weather_r2_narr) <- c("R2", "adjR2", "RMSE_test", "R2_test")

# weather_r2_narr
# R2             0.90748820
# adjR2          0.88102536
# RMSE_test      0.08674076
# R2_test        0.89222388

## clim model cv
itr=3     # total number of fold cv
cores=detectCores()
cl <- makeCluster(cores[1]-2) #not to overload your computer
registerDoParallel(cl)

cv <- matrix(NA, itr, 2)
trainR2 <- matrix(NA, itr, 1)
trainR2_adj <- matrix(NA, itr, 1)
cv_result_w <- foreach(k=1:itr, .combine=rbind, .packages= c("data.table", "splines")) %dopar% { 
  train <- DW_rmna1[year!=(2015+k), ]
  test <- DW_rmna1[year==(2015+k), ]
  fit_cv <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
               + cdh_18 + hdh_18 + climH + climC, 
               data = train)
  trainR2_adj[k,] <- var(exp(predict(fit_cv, train)))/var(train$demand)   # adjust R2 to compare linear case
  trainR2[k,] <- summary(fit_cv)$r.squared
  cv[k,] <- RMSE_R2_log_v1(fit_cv, test)
  c(trainR2[k,], trainR2_adj[k,], cv[k,])
}

#stop cluster
stopCluster(cl)

clim_r2_narr <- colMeans(cv_result_w)
clim_r2_narr <- data.frame(clim_r2_narr)
rownames(clim_r2_narr) <- c("R2", "adjR2", "RMSE_test", "R2_test")

# clim_r2_narr
# R2          0.91963449
# adjR2       0.90308697
# RMSE_test   0.07978919
# R2_test     0.90681053


####################################
##### R2 for the rest of BAs #######
####################################

# read all demand data
DWe15_clim <- readRDS("Sisi/ERA5/DWe15_era5.RDS")
DWe15_clim <- data.table(DWe15_clim)
DWw15_clim <- readRDS("Sisi/ERA5/DWw15_era5.RDS")
DWw15_clim <- data.table(DWw15_clim)

DWe15_clim_narr <- readRDS("Sisi/ERA5/DWe15_narr.RDS")
DWe15_clim_narr <- data.table(DWe15_clim_narr)
DWw15_clim_narr <- readRDS("Sisi/ERA5/DWw15_narr.RDS")
DWw15_clim_narr <- data.table(DWw15_clim_narr)

hour_df <- 5
yhour_df <- 5

source("Sisi/ERA5/functions.R")

# function to calc adj r2 for east and west BAs
adj.r2 <- function(demanddata){
  
  # demanddata: DWe15 or DWw15 data for narr or era5
  
  adjr2 <- matrix(NA, 15, 2)
  rmse <- matrix(NA, 15, 2)
  for (i in 1:15){
    DW_rmna <- demanddata[sf_id == i, ]
    weather_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
                    + cdh_18 + hdh_18, 
                    data = DW_rmna)
    clim_m <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = yhour_df)*factor(weekdaynum)
                 + cdh_18 + hdh_18 + climH + climC, 
                 data = DW_rmna)
    adjr2_w <- summary(weather_m)$adj.r.squared
    adjr2_c <- summary(clim_m)$adj.r.squared
    adjr2[i, ] <- cbind(adjr2_w, adjr2_c)
    # calc RMSE for both models
    p_w <- predict(weather_m, DW_rmna)
    p_c <- predict(clim_m, DW_rmna)
    res_w <- log(DW_rmna$demand) - p_w
    res_c <- log(DW_rmna$demand) - p_c
    RMSE_w <- sqrt(mean(res_w^2))
    RMSE_c <- sqrt(mean(res_c^2))
    rmse[i, ] <- cbind(RMSE_w, RMSE_c)
  }
  adjr2 <- data.frame(adjr2)
  colnames(adjr2) <- c("Weather Model", "Climate Model")
  rmse <- data.frame(rmse)
  colnames(rmse) <- c("Weather Model", "Climate Model")
  return(list(adjr2, rmse))
}

# run r2 function for all the data and BA
r2era5_e <- adj.r2(DWe15_clim)
r2era5_w <- adj.r2(DWw15_clim)
r2narr_e <- adj.r2(DWe15_clim_narr)
r2narr_w <- adj.r2(DWw15_clim_narr)

# combine data for table and visualization
r2_e <- cbind(r2era5_e[[1]], r2narr_e[[1]], r2era5_e[[2]], r2narr_e[[2]])
colnames(r2_e) <- c("era5 weather", "era5 climate", "narr weather", "narr climate", "era5_w_rmse", "era5_c_rmse", "narr_w_rmse", "narr_c_rmse")

r2_w <- cbind(r2era5_w[[1]], r2narr_w[[1]], r2era5_w[[2]], r2narr_w[[2]])
colnames(r2_w) <- c("era5 weather", "era5 climate", "narr weather", "narr climate", "era5_w_rmse", "era5_c_rmse", "narr_w_rmse", "narr_c_rmse")

r2_all <- list(r2_e, r2_w)
names(r2_all) <- c("r2 east", "r2 west")
saveRDS(r2_all, "Sisi/ERA5/r2_all.RDS")

#### visualization ###
r2_all <- readRDS("Sisi/ERA5/r2_all.RDS")
r2_e <- r2_all$`r2 east`
r2_w <- r2_all$`r2 west`
r2_e <- data.table(r2_e)
r2_w <- data.table(r2_w)

r2_e[, diff_w := `era5 weather`- `narr weather`]
r2_e[, diff_c := `era5 climate` - `narr climate`]
r2_e[, BA := as.numeric(rownames(r2_e))]
r2_e[, diff_w_rmse := (narr_w_rmse - era5_w_rmse)/narr_w_rmse*100]
r2_e[, diff_c_rmse := (narr_c_rmse - era5_c_rmse)/narr_c_rmse*100]

r2_w[, diff_w := `era5 weather`- `narr weather`]
r2_w[, diff_c := `era5 climate` - `narr climate`]
r2_w[, BA := as.numeric(rownames(r2_w))]
r2_w[, diff_w_rmse := (narr_w_rmse - era5_w_rmse)/narr_w_rmse*100]
r2_w[, diff_c_rmse := (narr_c_rmse - era5_c_rmse)/narr_c_rmse*100]


##########################################
# test plots
ggplot(data = r2_e) +
  geom_line(aes(x = BA, y = `era5 weather`)) +
  geom_line(aes(x = BA, y = `narr weather`), color = 'red') 

ggplot(data = r2_e) +
  geom_line(aes(x = BA, y = `era5 climate`)) +
  geom_line(aes(x = BA, y = `narr climate`), color = 'red') 

ggplot(data = r2_w) +
  geom_line(aes(x = BA, y = `era5 weather`)) +
  geom_line(aes(x = BA, y = `narr weather`), color = 'red')

ggplot(data = r2_w) +
  geom_line(aes(x = BA, y = `era5 climate`)) +
  geom_line(aes(x = BA, y = `narr climate`), color = 'red') 

#########################################
##          plots for east IC         ###
#########################################
#function to plot all the model together for east / west IC
model.plot <- function(r2_e){
  # r2_e: r2 data set for east/west IC
  gg_e_diff <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_w)) %>%
    ggplot( aes(x=BA, y=diff_w)) +
    geom_bar(stat="identity", fill="#f68060", alpha=.6, width=.5) +
    coord_flip() +
    xlab("BA") +
    ylab("Adjusted R-squared") +
    ggtitle("R2 difference") +
    theme_bw()
  
  gg_e <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_w)) %>%
    ggplot(aes(x=BA)) +
    geom_linerange(aes(ymin = `narr weather`, ymax = `era5 weather`), color = 'red', size = 2, alpha = 0.5, show.legend = FALSE) +
    geom_point(aes(y = `era5 weather`, color = 'ERA5'), size = 2) +
    geom_point(aes(y = `narr weather`, color = 'NARR'), size = 2) +
    scale_colour_manual(name="Dateset", values = c("ERA5"="black", "NARR"="red")) +
    xlab("") +
    ylab("Adjusted R-squared") +
    coord_flip() +
    ggtitle("Weather Model") +
    theme(legend.position = c(0.95,0.5))
  
  ## plots for climate model east IC
  gg_e_diffc <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_c)) %>%
    ggplot(aes(x=BA, y=diff_c)) +
    geom_bar(stat="identity", fill="#f68060", alpha=.6, width=.5) +
    coord_flip() +
    xlab("BA") +
    ylab("Adjusted R-squared") +
    ggtitle("") +
    theme_bw()
  
  gg_ec <- r2_e %>%
    mutate(BA = fct_reorder(as.factor(BA), diff_c)) %>%
    ggplot(aes(x=BA)) +
    geom_linerange(aes(ymin = `narr climate`, ymax = `era5 climate`), color = 'red', size = 2, alpha = 0.5, show.legend = FALSE) +
    geom_point(aes(y = `era5 climate`, color = 'ERA5'), size = 2, show.legend = FALSE) +
    geom_point(aes(y = `narr climate`, color = 'NARR'), size = 2, show.legend = FALSE) +
    scale_colour_manual(name="Dateset", values = c("ERA5"="black", "NARR"="red")) +
    xlab("") +
    ylab("Adjusted R-squared") +
    coord_flip() +
    ggtitle("Climate Model")
  
  return(grid.arrange(gg_e_diff, gg_e, gg_e_diffc, gg_ec, widths = c(1, 3)))
}

model.plot(r2_e)
model.plot(r2_w)


