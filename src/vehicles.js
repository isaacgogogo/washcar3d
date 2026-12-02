import {
  buildKeiSuv,
  buildKeiDeliveryVan,
  buildSportsCoupe,
  buildFireTruck,
  buildAmbulance,
} from './vehicles-part1.js';
import {
  buildPolicePatrol,
  buildGarbageTruck,
  buildCityBus,
  buildPickup4x4,
  buildVintageClassicCar,
} from './vehicles-part2.js';

export const VEHICLE_BUILDERS = [
  { id: '01_kei_suv',      name: 'K-Wash Mini SUV',       jp: '軽クロスオーバー',   tier: 'free',    builder: buildKeiSuv },
  { id: '02_kei_van',      name: 'Kei Delivery Van',      jp: '宅配軽バン',         tier: 'free',    builder: buildKeiDeliveryVan },
  { id: '03_sports_coupe', name: 'Sakura GT Coupe',       jp: 'JDM スポーツクーペ', tier: 'unlock',  builder: buildSportsCoupe },
  { id: '04_fire_truck',   name: 'Japanese Fire Engine',  jp: '消防ポンプはしご車', tier: 'pack_pro', builder: buildFireTruck },
  { id: '05_ambulance',    name: 'HiMedic Ambulance',     jp: '高規格救急車',       tier: 'pack_pro', builder: buildAmbulance },
  { id: '06_police_patrol',name: 'Tokyo Patrol Car',      jp: 'パトカー（警視庁風）', tier: 'pack_pro', builder: buildPolicePatrol },
  { id: '07_garbage_truck',name: 'Eco Garbage Truck',     jp: '塵芥収集車',         tier: 'pack_city', builder: buildGarbageTruck },
  { id: '08_city_bus',     name: 'Japanese Route Bus',    jp: '都市路線バス',       tier: 'pack_city', builder: buildCityBus },
  { id: '09_pickup_4x4',   name: '4x4 Off-Road Pickup',   jp: 'オフロード 4WD',     tier: 'unlock',  builder: buildPickup4x4 },
  { id: '10_vintage_car',  name: 'Classic Vintage Coupe', jp: 'クラシック・ビンテージ', tier: 'bay_4',    builder: buildVintageClassicCar },
];

export function generateAllVehicles() {
  return VEHICLE_BUILDERS.map((entry) => ({
    ...entry,
    model: entry.builder(),
  }));
}
