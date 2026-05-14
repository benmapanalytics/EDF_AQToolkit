library(sf)
library(stringr)
library(PopGrid2)
library(data.table)

# Open 2020 census tract shapefiles from BenMAP
# divide into states using ROW variable 
# where first two digits indicate state and last three digits indicate county
# run popgrid for tracts within each state using 2020 census data
shape <- st_read(dsn = "./BenMAP_Tract_Shapefiles/", layer = "US Census Tracts (from BenMAP)")
shape$states <- str_sub(str_pad(shape$ROW, 5, "left", pad = "0"), 1, 2)
for (s in rev(sort(unique(shape$states)))) { # loop over unique states
  # create temporary file with tracts from state 's'
  state_tracts <- shape[which(shape$states == s), ]
  st_write(obj = state_tracts, 
           dsn = "./BenMAP_Population_Input/popgrid/",
           layer = paste0("USA_CT_Grids_Dissolve_state", s, ".shp"),
           driver = "ESRI Shapefile", append = FALSE)
  # run popgrid for tracts in state 's', using 2020 census data
  run_aggregation(
    mode        = "tract",
    year        = 2020, 
    variables   = NULL,  
    area_weight = FALSE, 
    states      = s, 
    output_path = "./popgrid/",  
    output_name = paste0("USA_CT_popgrid_state", s), 
    overwrite   = TRUE     
  )
  popgrid_dat <- st_read(dsn = "./popgrid/", layer = paste0("USA_CT_popgrid_state", s))
  # remove temporary state shape file
  file.remove(paste0("./BenMAP_Population_Input/popgrid/USA_CT_Grids_Dissolve_state", s, 
                     c(".dbf", ".prj", ".shp", ".shx")))
} # end loop over states


# Combine census data from popgrid for all states into a single file
state_tracts <- do.call(rbind, lapply(unique(shape$states), function(s) {
  st_read(dsn = "./BenMAP_Population_Input/popgrid/", layer = paste0("USA_CT_popgrid_state", s))
}))
state_weights <- rbindlist(lapply(unique(shape$states), function(s) {
  fread(paste0("./BenMAP_Population_Input/popgrid/USA_CT_popgrid_state", s, "_weights.csv"))
}))
state_pops <- rbindlist(lapply(unique(shape$states), function(s) {
  fread(paste0("./BenMAP_Population_Input/popgrid/USA_CT_popgrid_state", s, ".csv"))
}))
st_write(obj = state_tracts, dsn = "./BenMAP_Population_Input/popgrid/", layer = "USA_CT_popgrid.shp",
         driver = "ESRI Shapefile")
fwrite(state_weights, "./BenMAP_Population_Input/popgrid/USA_CT_popgrid_weights.csv")
fwrite(state_pops, "./BenMAP_Population_Input/popgrid/USA_CT_popgrid.csv")
