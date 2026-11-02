# 2. Calculate population weighted DDs for each consolidated BA
#This files calculates weighted degree hour measures for each BA. Here BA refers to the consolidated BAs calculated in mergeBAs.R
#process
# calculate climate variable for each cell
#A: calculate population weight for each cell in the BA. Note that these weights change for each set of shapefiles (15 vs 10 vs 5). If Aij is the share of the area of cell i that is located in BA j (this will be 1 for cells entirely in the BA, 0 for cells outside the BA, and 0-1 where the BA borders intersect part of the cell) and Pi is the population living in cell i. Assume that population is uniformly distributed in the cell (not a realistic assumption but simplifies things greatly) then the population of the cell that lives in BA is Pij = Aij x Pi. The weight given to cell i for calculating weather in BA j is Pij / sum_i(Pij). This process is somewhat slow (on the order of several minutes). Note that these weights will change for each SF set because the BA boundries change.
#B: Merge the two datasets and take weighted average of DH in each BA-hour

# 5/2/2022: use Merra2 weather data
# need to convert time from min to hour and add Date/time back to raster brick
# run on my pc

rm(list = ls())
# setwd("~/Documents/")
setwd("C:/Users/zhssk/Documents/UHM PhD/")

library(rgdal)
library(raster)
library(ncdf4)
library(data.table)
library(fasttime)
library(ggplot2)
library(zoo)
library(parallel)
library(stringr)

do.fn <- T
if (do.fn){
  
  extract.temp.at.cells <- function(temp.brick, cells){
    # edited for Merra2 date time specificly
    temp.values <- setDT(extract(temp.brick, cells, df = T))[, cell := as.integer(cells)][, ID := NULL] #note that ID here is jsut rowname from extract
    setkey(temp.values, cell)
    names(temp.values)[1:24] <- 0:23   # change mins to hours
    temp.values <- melt(temp.values, id.vars = c("cell"), variable.name = "date_time")
    # read date from file names
    filename <- temp.brick@file@name
    datestr <- str_sub(filename, -16, -9)
    # combine date and time
    temp.values[, date_time_f := as.POSIXct(paste0(datestr, date_time), format = "%Y%m%d %H", tz = 'UTC')]
    temp.values[, date_time := NULL]
    setnames(temp.values, "date_time_f", "date_time")
    return(temp.values)
  }
  
  interpolate.temp.by.cell <- function(cell.dt){
    setkey(cell.dt, cell, date_time)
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
    ba.temp <- full.temp.dt[ba.pop.dt, nomatch = 0] 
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
sf <- readOGR("ElectricityProject/Sisi/MERRA2/BA_SF/Control_Areas_LCC.shp")
sf@bbox <- matrix(c(-173, -8, -47, 91), ncol = 2)  #extend extent to make sure we get all border cells
sf.w.15 <- readOGR("ElectricityProject/Sisi/MERRA2/BA_SF/aggregated/west/west_15.shp")
sf.e.15 <- readOGR("ElectricityProject/Sisi/MERRA2/BA_SF/aggregated/east/east_15.shp")
sf.t <- readOGR("ElectricityProject/Sisi/MERRA2/BA_SF/aggregated/ercot/ercot.shp")
#split shapefiles
sf.w.15.l <- split(sf.w.15, sf.w.15$ID)
sf.e.15.l <- split(sf.e.15, sf.e.15$ID)
sf.t.l <- split(sf.t, sf.t$ID)
sf.list <-list(
  "w.15" = sf.w.15.l,
  "e.15" = sf.e.15.l,
  "m.t" = sf.t.l
)


### read in temp brick for each day - data in hard drive
files <- list.files("D:/MERRA2/Data/")
n <- length(files)

dateprint <- matrix(NA, n, 1)
merra2.brick.list <- list()
for (i in 1:n){
  merra2.brick <- brick(files[i], varname = 'T2M')   # read each file
  # convert mins to hour for time and add date/time to the raster
  t <- getZ(merra2.brick)/60
  filename <- merra2.brick@file@name
  datestr <- str_sub(filename, -16, -9)
  datetime <- as.POSIXct(paste0(datestr, t), format = "%Y%m%d %H", tz = 'UTC')
  dateprint[i, 1] <- as.character(as.Date(datestr, format = "%Y%m%d"))
  merra2.brick.list[[i]] <- setZ(merra2.brick, datetime, name = "Date/time")
}

names(merra2.brick.list) <- dateprint

# crop for each temp raster
cl <- makeCluster(4)
clusterEvalQ(cl, {
  library(raster)
})
all.temp <- parLapply(cl, merra2.brick.list, crop, sf)
stopCluster(cl)


### read in pop data for 2010
pop <- raster("ElectricityProject/usgrid_data_2010/geotiff/uspop10.tif")
pop <- aggregate(pop, fact=32, fun = sum)
pop <- projectRaster(pop, to = all.temp[[1]]) #match CRS to temp data and match resolution

#calc pop weight
big.cl <- makeCluster(6)
clusterEvalQ(big.cl, {
  library(data.table)
  library(raster)
  library(parallel)
})
clusterExport(big.cl, "calc.pop.weight")
pop.dt.list <- parLapply(big.cl, sf.list, calc.pop.dt, pop = pop, ncl = 5)
stopCluster(big.cl)

lapply(pop.dt.list, function(dt) setkey(dt, ID, cell))
lapply(1:length(pop.dt.list), function(k) pop.dt.list[[k]][, sf := names(pop.dt.list)[[k]]])
pop.dt <- rbindlist(pop.dt.list)
pop.dt[, sf := as.factor(sf)]
pop.dt[, cell := as.integer(cell)]
setkey(pop.dt, sf, ID, cell)
saveRDS(pop.dt, "ElectricityProject/Sisi/MERRA2/popweight.RDS")
pop.dt <- readRDS("ElectricityProject/Sisi/MERRA2/popweight.RDS")
pop.cells <- pop.dt[, unique(cell)]

#extract temp values in all pop cells
cl <- makeCluster(4)
clusterEvalQ(cl, {
  library(raster)
  library(data.table)
  library(fasttime)
  library(stringr)
})
temp.dt <- parLapply(cl, all.temp, extract.temp.at.cells, cells = pop.cells) 
stopCluster(cl)

temp.dt <- rbindlist(temp.dt)
setkey(temp.dt, cell, date_time)
temp.dt <- split(temp.dt, by = "cell")

# calc DH - no need interpolate in this case
cl <- makeCluster(8)
clusterEvalQ(cl, {
  library(data.table)
  library(zoo)
})
temp.dt <- parLapply(cl, temp.dt, interpolate.temp.by.cell) 
stopCluster(cl)
temp.dt <- rbindlist(temp.dt) 
setkey(temp.dt, cell, date_time)

saveRDS(temp.dt, "ElectricityProject/Sisi/MERRA2/temp_by_cell.RDS") #this takes very long to save

################################################################

temp.dt <- readRDS("ElectricityProject/Sisi/MERRA2/temp_by_cell.RDS")

## calculate 3 years climate average
t_c <- temp.dt[, list(climH = mean(hdh_18), climC = mean(cdh_18)), by = list(cell)]
setkey(t_c, cell)
saveRDS(t_c, "ElectricityProject/Sisi/MERRA2/clima_avg.RDS")

#merge in temp values to pop
pop.dt <- readRDS("ElectricityProject/Sisi/MERRA2/popweight.RDS")
pop.cells <- pop.dt[, unique(cell)]
pop.dt <- split(pop.dt, by = c("sf", "ID"), drop = T)
lapply(pop.dt, function(dt) setkey(dt, cell))

# merge the climate avg with temp per cell data temp.dt
t_merge <- temp.dt[t_c, ]
t_merge_avg <- t_merge[, list(value, date_time, cdh_18, hdh_18, climH, climC, 
                                climH_H = climH*hdh_18, climC_C = climC*cdh_18), 
                         by = list(cell)]
setkey(t_merge_avg, cell)
wdh_clim.dt <- lapply(pop.dt, calc.wdh.by.ID.clim, full.temp.dt = t_merge_avg)
wdh_clim.dt <- rbindlist(wdh_clim.dt) # climH and climC are climate and hdh/cdh interaction term
setkey(wdh_clim.dt, sf, ID, date_time)
saveRDS(wdh_clim.dt, "ElectricityProject/Sisi/MERRA2/wdh_clim.RDS")


