library(sf)
library(sp)
library(data.table)


# Read in city boundaries, exclude AK, HI
city_boundaries <- st_make_valid(st_read(dsn = "City_Boundaries/",
                                       layer = "CityBoundaries"))
city_boundaries <- city_boundaries[which(!(city_boundaries$ST %in% c("AK", "HI"))),]

# Read in BenMAP 2020 census tract boundaries
tracts_sf <- st_make_valid(st_transform(
  st_read("BenMAP_Tract_Shapefiles/US Census Tracts (from BenMAP).shp"),
  crs = st_crs(city_boundaries)))

# Compute intersection, use small buffer to exclude only edge overlap
tracts_in_city <- st_intersects(st_buffer(city_boundaries, -10), tracts_sf)

# Load exposures
no2 <- fread("BenMAP_Exposure_Input/NO2/TROPOMI_NO2_Annual2019_BenMAP_Input.csv")
pm25 <- fread("BenMAP_Exposure_Input/PM2.5/EPHT_PM25_Annual2019_BenMAP_Input.csv")
o3 <- fread("BenMAP_Exposure_Input/O3/EPHT_O3_Apr_Oct2019_BenMAP_Input.csv")
combined <-
  merge(merge(no2[, .(Column, Row, NO2 = Values)], 
              pm25[, .(Column, Row, PM25 = Values)], by = c("Column", "Row"), all = TRUE),
        o3[, .(Column, Row, O3 = Values)], by = c("Column", "Row"), all = TRUE)

# Create data table for 'control' exposures within each city
city_pollutants <- lapply(seq_along(tracts_in_city), function(i) {
  merge(data.table(Column = tracts_sf[tracts_in_city[[i]],]$COL,
                   Row = tracts_sf[tracts_in_city[[i]],]$ROW),
        combined, by = c("Column", "Row"), all.x = TRUE)
})

# Create baseline and control files for each city
for (i in seq_along(city_boundaries$NAME)) {
  dir.name <- paste0("BenMAP_Exposure_Input/Cities/",
                     city_boundaries[i,]$NAME, "_", city_boundaries[i,]$ST)
  cat("\n", dir.name)
  if (!dir.exists(dir.name))
    dir.create(dir.name)
  
  # Baseline NO2
  fwrite(data.table(Column = city_pollutants[[i]]$Column,
                    Row = city_pollutants[[i]]$Row, 
                    Metric = "D1HourMax",
                    `Seasonal Metric` = "",
                    `Annual Metric` = "Mean",
                    Values = city_pollutants[[i]]$NO2),
         paste0(dir.name, "/NO2_baseline.csv"), row.names = FALSE, scipen = 50)
  
  # Control (median or lower) NO2
  fwrite(data.table(Column = city_pollutants[[i]]$Column,
                    Row = city_pollutants[[i]]$Row, 
                    Metric = "D1HourMax",
                    `Seasonal Metric` = "",
                    `Annual Metric` = "Mean",
                    Values = pmin(city_pollutants[[i]]$NO2, median(city_pollutants[[i]]$NO2, na.rm = T))),
         paste0(dir.name, "/NO2_control_median_tract.csv"), row.names = FALSE, scipen = 50)
  
  # Baseline PM2.5
  fwrite(data.table(Column = city_pollutants[[i]]$Column,
                    Row = city_pollutants[[i]]$Row, 
                    Metric = "D24HourMean",
                    `Seasonal Metric` = "QuarterlyMean",
                    `Annual Metric` = "Mean",
                    Values = city_pollutants[[i]]$PM25),
         paste0(dir.name, "/PM25_baseline.csv"), row.names = FALSE, scipen = 50)
  
  # Control (median or lower) PM2.5
  fwrite(data.table(Column = city_pollutants[[i]]$Column,
                    Row = city_pollutants[[i]]$Row, 
                     Metric = "D24HourMean",
                     `Seasonal Metric` = "QuarterlyMean",
                     `Annual Metric` = "Mean",
                    Values = pmin(city_pollutants[[i]]$PM25, median(city_pollutants[[i]]$PM25, na.rm = T))),
         paste0(dir.name, "/PM25_control_median_tract.csv"), row.names = FALSE, scipen = 50)
  
  # Baseline O3
  fwrite(data.table(Column = city_pollutants[[i]]$Column,
                    Row = city_pollutants[[i]]$Row, 
                    Metric = "D8HourMax",
                    `Seasonal Metric` = "",
                    `Annual Metric` = "Mean",
                    Values = city_pollutants[[i]]$O3),
         paste0(dir.name, "/O3_baseline.csv"), row.names = FALSE, scipen = 50)
  
  # Control (median or lower) O3
  fwrite(data.table(Column = city_pollutants[[i]]$Column,
                    Row = city_pollutants[[i]]$Row, 
                    Metric = "D8HourMax",
                    `Seasonal Metric` = "",
                    `Annual Metric` = "Mean",
                    Values = pmin(city_pollutants[[i]]$O3, median(city_pollutants[[i]]$O3, na.rm = T))),
         paste0(dir.name, "/O3_control_median_tract.csv"), row.names = FALSE, scipen = 50)
  
  
} # end loop over city


# QA City populations
pop <- fread("BenMAP_Population_Input/POPULATIONENTRIES.csv")
pop_ct <- pop[, .(Pop = sum(VVALUE)), by = .(ROW, CCOLUMN)]
city_boundaries$POP2020 <-
  sapply(seq_along(city_boundaries$NAME), function(i) {
    sum(merge(tracts_sf[tracts_in_city[[i]],], 
              pop_ct, 
              by.x = c("ROW", "COL"), by.y = c("ROW", "CCOLUMN"))$Pop)
  })
plot(POP2020~POP2010, city_boundaries)
# points(POP2020~POP2010, city_boundaries[54,], col = "red", pch = 16)
