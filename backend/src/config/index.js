'use strict';

const config = Object.freeze({
  nodeEnv: process.env.NODE_ENV || 'development',
  port: Number(process.env.PORT) || 3000,
  host: process.env.HOST || '0.0.0.0',
  corsOrigin: process.env.CORS_ORIGIN || '*',
  jsonLimit: process.env.JSON_LIMIT || '16kb',
  dataFile: process.env.DATA_FILE || '',
  defaultContinent: process.env.DEFAULT_CONTINENT || 'Desconocido',
  maxPopulation: Number(process.env.MAX_POPULATION) || 100000000
});

module.exports = config;
