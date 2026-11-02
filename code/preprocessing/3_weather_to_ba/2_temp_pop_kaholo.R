#2. Calculate population weighted DDs for each consolidated BA
#This files calculates weighted degree hour measures for each BA. Here BA refers to the consolidated BAs calculated in mergeBAs.R
#process
# calculate climate variable for each cell
#A: calculate population weight for each cell in the BA. Note that these weights change for each set of shapefiles (15 vs 10 vs 5). If Aij is the share of the area of cell i that is located in BA j (this will be 1 for cells entirely in the BA, 0 for cells outside the BA, and 0-1 where the BA borders intersect part of the cell) and Pi is the population living in cell i. Assume that population is uniformly distributed in the cell (not a realistic assumption but simplifies things greatly) then the population of the cell that lives in BA is Pij = Aij x Pi. The weight given to cell i for calculating weather in BA j is Pij / sum_i(Pij). This process is somewhat slow (on the order of several minutes). Note that these weights will change for each SF set because the BA boundries change.
#B: Merge the two datasets and take weighted average of DH in each BA-hour

# 4/4/2022: use era5 weather data
# run 3 year avg for narr data as well
# run on Kaholo



setwd("~/Documents/")
rm(list = ls())
gc()

library(rgdal)
library(raster)
library(ncdf4)
library(data.table)
library(fasttime)
library(ggplot2)
library(zoo)
library(parallel)

do.fn <- T

if (do.fn){
  
  extract.temp.at.cells <- function(temp.brick, cells){
    temp.values <- setDT(extract(temp.brick, cells, df = T))[, cell := as.integer(cells)][, ID := NULL] #note that ID here is jsut rowname from extract
    setkey(temp.values, cell)
    temp.values <- melt(temp.values, id.vars = c("cell"), variable.name = "date_time")
    temp.values[, date_time_f := as.POSIXct(round(fastPOSIXct(substring(date_time, 2), tz = "UTC"), "hours")), by = date_time]
    temp.values[, date_time := NULL]
    setnames(temp.values, "date_time_f", "date_time")
    return(temp.values)
  }
  
  interpolate.temp.by.cell <- function(cell.dt){
    #fill in NA values
    # cell.dt <- cell.dt[CJ(unique(cell), seq(min(date_time), max(date_time), by = "hour"))]
    setkey(cell.dt, cell, date_time)
    #interpolate missing with spline
    # cell.dt[, value := as.numeric(na.spline(ts(value)))]
    #calc cdh and hdh
    cell.dt[, value := value - 273.15] #this is to convert from K (ERA5 default) to C
    cell.dt[, cdh_18 := pmax(value - 18, 0)]
    cell.dt[, hdh_18 := pmax(18 - value, 0)]
    return(cell.dt)
  }
  
  calc.pop.weight <- function(sf, pop){
    #sf shoudl be a single shape file for one BA
    #pop should be the full population grid
    pop.dt <- setDT(extract(pop, sf, df = T, cellnumbers = T, weights = T, normalizeWeights = F))[, ID := sf$ID]
    pop.dt <- pop.dt[uspop10 > 0] #remove cells with zero population and zero weight
    pop.dt[, `:=`(ID = as.integer(ID, cell = as.integer(cell)))]
    pop.dt[, w.pop := uspop10 * weight] #this is the weighted population: number of people in cell * share of cell that is in sf. Assume that population is uniform over the cell
    pop.dt[, w := w.pop / sum(w.pop), by = ID]
    pop.dt[, `:=`(uspop10 = NULL, weight = NULL, w.pop = NULL)] #remove unused columns to save memory
    setkey(pop.dt, ID, cell)
    return(pop.dt)
  }
  
  calc.pop.dt <- function(sf.list, pop, ncl){
    #calc pop weight
    cl <- makeCluster(ncl)
    clusterEvalQ(cl, {
      library(data.table)
      library(raster)
    })
    pop.dt <- parLapplyLB(cl, sf.list, calc.pop.weight, pop = pop)
    stopCluster(cl)
    return(rbindlist(pop.dt))
  }
  
  calc.wdh.by.ID.v2 <- function(ba.pop.dt, full.temp.dt){
    #pop.dt should be the population weights for all of the cells in BA i
    #full.temp.dt should be the full temperature history for all cells in US
    ba.temp <- full.temp.dt[ba.pop.dt, nomatch = 0] ## mistake here! temp.dt doesn't exist!!!
    setkey(ba.temp, date_time)
    
    wdh <- ba.temp[, list(temp = sum(value * w), hdh_18 = sum(hdh_18 * w), cdh_18 = sum(cdh_18 * w)), by = list(sf, ID, date_time)]
    setkey(wdh, date_time)
    return(wdh)
  }
  
  # use for adding climate variables
  calc.wdh.by.ID.clim <- function(ba.pop.dt, full.temp.dt){
    #pop.dt should be the population weights for all of the cells in BA i
    #full.temp.dt should be the full temperature history for all cells in US
    ba.temp <- full.temp.dt[ba.pop.dt, nomatch = 0] 
    setkey(ba.temp, date_time)
    
    wdh <- ba.temp[, list(temp = sum(value * w), hdh_18 = sum(hdh_18 * w), cdh_18 = sum(cdh_18 * w),
                          climH = sum(climH_H * w), climC = sum(climC_C * w)), 
                   by = list(sf, ID, date_time)]
    setkey(wdh, date_time)
    return(wdh)
  }
  
}

#read in BA shapefile - reprojected with era5 data
sf <- readOGR("Electricity project/ERA5/BA_SF/Control_Areas_LCC.shp")
sf@bbox <- matrix(c(-125, 24, -66, 50), ncol = 2)  #extend extent to make sure we get all border cells
sf.w.15 <- readOGR("Electricity project/ERA5/BA_SF/aggregated/west/west_15.shp")
sf.e.15 <- readOGR("Electricity project/ERA5/BA_SF/aggregated/east/east_15.shp")
sf.t <- readOGR("Electricity project/ERA5/BA_SF/aggregated/ercot/ercot.shp")
#split shapefiles
sf.w.15.l <- split(sf.w.15, sf.w.15$ID)
sf.e.15.l <- split(sf.e.15, sf.e.15$ID)
sf.t.l <- split(sf.t, sf.t$ID)
sf.list <-list(
  "w.15" = sf.w.15.l,
  "e.15" = sf.e.15.l,
  "m.t" = sf.t.l
)

#read in temp brick for each day
n <- 365*3+1   # total number of days
i <- 0
dateprint <- matrix(NA, n, 1)
all_temp <- list()
for (y in 2016:2018){
  for (m in 1:12){
    for (d in 1:31){
      tryCatch({
        as.Date(paste0(y,"/",m,"/",d))
        i <- i +1
        dateprint[i, 1] <- print(paste0(y,"/",m,"/",d))
        all_temp[[i]] <- brick(paste0("ERA5land/tempPrecLand", y, "_", m, "_", d,".nc"))
        # all_temp_r[[i]] <- rotate(all_temp)
        # temp_us[[i]] <- crop(all_temp_r, sf)
        }, error = function(e) {cat("ERROR :",conditionMessage(e), "\n")})  
    }
  }
}
names(all_temp) <- dateprint

#crop temp bricks
# function to match extent and crop temperature raster to shape file
crop.temp <- function(temp, sf){
  temp_r <- rotate(temp)
  temp_us <- crop(temp_r, sf)
  return(temp_us)
}
# crop for each temp raster
t0 <- proc.time()
cl <- makeCluster(8)
  clusterEvalQ(cl, {
    library(raster)
  })
  all.temp <- parLapply(cl, all_temp, crop.temp, sf)
stopCluster(cl)
t1 <- proc.time() #~15 sec

#read in pop data for 2010
pop <- raster("Electricity project/usgrid_data_2010/geotiff/uspop10.tif")
pop <- aggregate(pop, fact=32, fun = sum)
pop <- projectRaster(pop, to = all.temp[[1]]) #match CRS to temp data and match resolution

#calc pop weight
t0 <- proc.time()
big.cl <- makeCluster(6)
clusterEvalQ(big.cl, {
  library(data.table)
  library(raster)
  library(parallel)
})
clusterExport(big.cl, "calc.pop.weight")
pop.dt.list <- parLapply(big.cl, sf.list, calc.pop.dt, pop = pop, ncl = 5)
stopCluster(big.cl)
t1 <- proc.time() #~8 mins @ 6x5, probably faster at 6x6
lapply(pop.dt.list, function(dt) setkey(dt, ID, cell))
lapply(1:length(pop.dt.list), function(k) pop.dt.list[[k]][, sf := names(pop.dt.list)[[k]]])
pop.dt <- rbindlist(pop.dt.list)
pop.dt[, sf := as.factor(sf)]
pop.dt[, cell := as.integer(cell)]
setkey(pop.dt, sf, ID, cell)
saveRDS(pop.dt, "Electricity project/ERA5/popweight.RDS")
pop.dt <- readRDS("Electricity project/ERA5/popweight.RDS")
pop.cells <- pop.dt[, unique(cell)]

#extract temp values in all pop cells
cl <- makeCluster(4)
clusterEvalQ(cl, {
  library(raster)
  library(data.table)
  library(fasttime)
})
temp.dt <- parLapply(cl, all.temp, extract.temp.at.cells, cells = pop.cells) 
stopCluster(cl)
temp.dt <- lapply(temp.dt, function(x) x[!is.na(value)])   # remove all the NA values
# bind list in two part as rbindlist exceed the max row limit
temp1 <- temp.dt[[1]]
for (i in 2:(length(temp.dt)/2)){
  temp1 <- rbind(temp1, temp.dt[[i]])
}

temp2 <- temp.dt[[(length(temp.dt)/2+1)]]
for (i in (length(temp.dt)/2+2):length(temp.dt)){
  temp2 <- rbind(temp2, temp.dt[[i]])
}

# temp.dt <- rbindlist(temp.dt)
setkey(temp1, cell, date_time)
setkey(temp2, cell, date_time)

temp1 <- split(temp1, by = "cell")
temp2 <- split(temp2, by = "cell")

#interpolate missing temp in each cell and calc DH
t0 <- proc.time()
cl <- makeCluster(16)
clusterEvalQ(cl, {
  library(data.table)
  library(zoo)
})
temp.dt1 <- parLapply(cl, temp1, interpolate.temp.by.cell) # no error - depends on pc
stopCluster(cl)
temp.dt1 <- rbindlist(temp.dt1) # need to run this one again
setkey(temp.dt1, cell, date_time)
t1 <- proc.time() #~1.3 mins @ 32 cores
# run the same for temp2
cl <- makeCluster(16)
clusterEvalQ(cl, {
  library(data.table)
  library(zoo)
})
temp.dt2 <- parLapply(cl, temp2, interpolate.temp.by.cell) # no error - depends on pc
stopCluster(cl)
temp.dt2 <- rbindlist(temp.dt2) # need to run this one again
setkey(temp.dt2, cell, date_time)

saveRDS(temp.dt1, "Electricity project/ERA5/temp_by_cell1.RDS") #this takes very long to save
saveRDS(temp.dt2, "Electricity project/ERA5/temp_by_cell2.RDS") #this takes very long to save

################################################################

temp.dt1 <- readRDS("Electricity project/ERA5/temp_by_cell1.RDS")
temp.dt2 <- readRDS("Electricity project/ERA5/temp_by_cell2.RDS")

## calculate 3 years climate average
t1c <- temp.dt1[, list(climH = mean(hdh_18), climC = mean(cdh_18)), by = list(cell)]
t2c <- temp.dt2[, list(climH = mean(hdh_18), climC = mean(cdh_18)), by = list(cell)]
t_c <- rbind(t1c, t2c)
setkey(t_c, cell)
# 3 year climate avg per cell
tc_avg <- t_c[, list(climH = mean(climH), climC = mean(climC)), by = list(cell)]
saveRDS(tc_avg, "Electricity project/ERA5/clima_avg.RDS")
a <- readRDS("Electricity project/ERA5/clima_avg.RDS")

#merge in temp values to pop
pop.dt <- readRDS("Electricity project/ERA5/popweight.RDS")
pop.cells <- pop.dt[, unique(cell)]
pop.dt <- split(pop.dt, by = c("sf", "ID"), drop = T)
lapply(pop.dt, function(dt) setkey(dt, cell))

# merge the climate avg with temp per cell data temp.dt1 and temp.dt2 by cell
t_merge1 <- temp.dt1[tc_avg, ]
t_merge_avg1 <- t_merge1[, list(value, date_time, cdh_18, hdh_18, climH, climC, 
                                climH_H = climH*hdh_18, climC_C = climC*cdh_18), 
                         by = list(cell)]
setkey(t_merge_avg1, cell)
wdh_clim.dt1 <- lapply(pop.dt, calc.wdh.by.ID.clim, full.temp.dt = t_merge_avg1)
wdh_clim.dt1 <- rbindlist(wdh_clim.dt1) # climH and climC are climate and hdh/cdh interaction term
setkey(wdh_clim.dt1, sf, ID, date_time)
saveRDS(wdh_clim.dt1, "Electricity project/ERA5/wdh_clim1.RDS")

# use lapply for t_merge_avg2 - might need to remove t_merge1 in order to have space to run t_merge2
t_merge2 <- temp.dt2[tc_avg, ]
t_merge_avg2 <- t_merge2[, list(value, date_time, cdh_18, hdh_18, climH, climC, 
                                climH_H = climH*hdh_18, climC_C = climC*cdh_18), 
                         by = list(cell)]
setkey(t_merge_avg2, cell)
wdh_clim.dt2 <- lapply(pop.dt, calc.wdh.by.ID.clim, full.temp.dt = t_merge_avg2)
wdh_clim.dt2 <- rbindlist(wdh_clim.dt2) # climH and climC are climate and hdh/cdh interaction term
setkey(wdh_clim.dt2, sf, ID, date_time)
saveRDS(wdh_clim.dt2, "Electricity project/ERA5/wdh_clim2.RDS")

# combine wdh.dt and wdh.dt1
wdh_clim.dt1 <- readRDS("Electricity project/ERA5/wdh_clim1.RDS")
wdh.dt_all <- rbind(wdh_clim.dt1, wdh_clim.dt2)

#save
saveRDS(wdh.dt_all, "Electricity project/ERA5/wdh_clim.RDS")

#####################################################################
#### calc 3 year avg climate variable for NARR data as comparsion ###
#####################################################################
#read original pop data - reshaped according to narr data
pop.dt <- readRDS("Electricity project/popweight.RDS")
pop.cells <- pop.dt[, unique(cell)]
pop.dt <- split(pop.dt, by = c("sf", "ID"), drop = T)
lapply(pop.dt, function(dt) setkey(dt, cell))

# read NARR temp and select 2016-2018 then take avg
t1 <- readRDS("Electricity project/temp_by_cell.RDS")
t1 <- t1[year(date_time) > 2015]
t1_avg <- t1[, list(value, date_time, cdh_18, hdh_18, 
                    climH = mean(hdh_18), climC = mean(cdh_18),
                    climH_H = mean(hdh_18)*hdh_18, climC_C = mean(cdh_18)*cdh_18), 
             by = list(cell)]
setkey(t1_avg, cell)
wdh_clim.narr <- lapply(pop.dt, calc.wdh.by.ID.clim, full.temp.dt = t1_avg)
wdh_clim.narr <- rbindlist(wdh_clim.narr) # climH and climC are climate and hdh/cdh interaction term
setkey(wdh_clim.narr, sf, ID, date_time)
saveRDS(wdh_clim.narr, "Electricity project/ERA5/wdh_clim_narr.RDS")



