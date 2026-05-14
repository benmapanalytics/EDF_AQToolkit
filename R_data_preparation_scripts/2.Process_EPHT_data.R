# EPHT data source: https://ephtracking.cdc.gov/download
# PM data (year 2019): https://data.cdc.gov/Environmental-Health-Toxicology/Daily-Census-Tract-Level-PM2-5-Concentrations-2016/96sd-hxdt/about_data
#  - data processed filtering to year 2019, aggregating average PM by census tract
# O3 data (year 2019 Apr-Oct): https://data.cdc.gov/Environmental-Health-Toxicology/Daily-Census-Tract-Level-Ozone-Concentrations-2016/hf2a-3ebq/about_data

library(data.table)
library(lubridate)
library(sf)
library(stringr)

# Load BenMAP 2020 Tract Shapefile
benmap <- st_read(dsn = "./BenMAP_Tract_Shapefiles/", layer = "US Census Tracts (from BenMAP)")

# Load Census crosswalk
tract_crosswalk <- fread("Census_data/tract_crosswalk_2010_2020.txt")
tract_crosswalk[, overlap_area := AREALAND_PART + AREAWATER_PART]
tract_crosswalk[, GEOID_TRACT_20_2 := str_pad(GEOID_TRACT_20, 11, "left", pad = "0")]
tract_crosswalk[, ROW := as.numeric(substr(GEOID_TRACT_20_2, 1, 5))]
tract_crosswalk[, COL := as.numeric(substr(GEOID_TRACT_20_2, 6, 11))]

# Process EPHT PM2.5 data, which is tied to 2010 census tracts
# Calculate a weighted average exposure for 2020 tracts using area overlap 
# with existing 2010 tracts.
EPHT_PM25 <- fread("EPHT_data/EPHT_2019Annual_CensusTract_PM2.5.csv")
EPHT_PM25_2010tract <-
  merge(tract_crosswalk[, .(GEOID_TRACT_10, overlap_area, ROW, COL)],
        EPHT_PM25, by.x = "GEOID_TRACT_10", by.y = "ctfips", all.x = TRUE)
  # remove tracts with missing exposure so weighted average weights sum to 1
EPHT_PM25_2010tract[!is.na(avg_ds_pm_pred),
                    total_area2020 := sum(overlap_area), by = .(ROW, COL)]
EPHT_PM25_2020tract <-
  EPHT_PM25_2010tract[!is.na(avg_ds_pm_pred), 
                      .(PM25 = sum(overlap_area * avg_ds_pm_pred / total_area2020)),
                      by = .(ROW, COL)]

fwrite(EPHT_PM25_2020tract[, .(Column = COL, Row = ROW, 
                     Metric = "D24HourMean",
                     `Seasonal Metric` = "QuarterlyMean",
                     `Annual Metric` = "Mean",
                     Values = PM25)],
       "BenMAP_Exposure_Input/PM2.5/EPHT_PM25_Annual2019_BenMAP_Input.csv", row.names = FALSE, scipen = 50)
fwrite(EPHT_PM25_2020tract[, .(Column = COL, Row = ROW, 
                     Metric = "D24HourMean",
                     `Seasonal Metric` = "QuarterlyMean",
                     `Annual Metric` = "Mean",
                     Values = 0)],
       "BenMAP_Exposure_Input/PM2.5/EPHT_PM25_Annual2019_Zero_BenMAP_Input.csv", row.names = FALSE, scipen = 50)

# Merge with BenMAP Shapefile
pm25_shape <-
  merge(benmap, EPHT_PM25_2020tract[, .(COL, ROW, PM25)],
        by = c("COL", "ROW"), all.x = TRUE)
st_write(pm25_shape, dsn = "./BenMAP_Exposure_Input/PM2.5/", 
         layer = "PM25_tracts.shp",
         driver = "ESRI Shapefile", append = FALSE)




# Process O3 data; convert from daily to warm season (Apr-Oct) average
EPHT_O3 <- fread("EPHT_data/EPHT_2019Daily_CensusTract_O3.csv")
EPHT_O3[, date2 := dmy(date)]
EPHT_O3[, month := month(date2)]
EPHT_O3[, ctfips2 := str_replace_all(ctfips, ",", "")]
EPHT_O3_Warm <- EPHT_O3[month %in% 4:10, .(O3 = mean(DS_O3_pred)), by = ctfips2]
EPHT_O3_Warm_2010tract <-
  merge(tract_crosswalk[, .(GEOID_TRACT_10 = as.character(GEOID_TRACT_10), 
                            overlap_area, ROW, COL)],
        EPHT_O3_Warm, by.x = "GEOID_TRACT_10", by.y = "ctfips2", all.x = TRUE)
  # remove tracts with missing exposure so weighted average weights sum to 1
EPHT_O3_Warm_2010tract[!is.na(O3), 
                    total_area2020 := sum(overlap_area), by = .(ROW, COL)]
EPHT_O3_Warm_2020tract <-
  EPHT_O3_Warm_2010tract[!is.na(O3), 
                         .(O3 = sum(overlap_area * O3 / total_area2020)),
                         by = .(ROW, COL)]

fwrite(EPHT_O3_Warm_2020tract[, .(Column = COL, Row = ROW, 
                     Metric = "D8HourMax",
                     `Seasonal Metric` = "",
                     `Annual Metric` = "Mean",
                     Values = O3)],
       "BenMAP_Exposure_Input/O3/EPHT_O3_Apr_Oct2019_BenMAP_Input.csv", row.names = FALSE, scipen = 50)
fwrite(EPHT_O3_Warm_2020tract[, .(Column = COL, Row = ROW, 
                     Metric = "D8HourMax",
                     `Seasonal Metric` = "",
                     `Annual Metric` = "Mean",
                     Values = 0)],
       "BenMAP_Exposure_Input/O3/EPHT_O3_Apr_Oct2019_Zero_BenMAP_Input.csv", row.names = FALSE, scipen = 50)

# Merge with BenMAP Shapefile
o3_shape <-
  merge(benmap, EPHT_O3_Warm_2020tract[, .(COL, ROW, O3)],
        by = c("COL", "ROW"), all.x = TRUE)
st_write(o3_shape, dsn = "./BenMAP_Exposure_Input/O3/", 
         layer = "O3_tracts.shp",
         driver = "ESRI Shapefile", append = FALSE)
