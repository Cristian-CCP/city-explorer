'use strict';

const fs = require('fs');
const path = require('path');
const { initialCities } = require('../data/cities');

function normalize(value) {
  return String(value || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

function buildKey(name, country) {
  return `${normalize(name)}|${normalize(country)}`;
}

function buildSearchToken(city) {
  return `${normalize(city.name)} ${normalize(city.country)} ${normalize(city.continent)}`;
}

class CityRepository {
  constructor(seed = initialCities, options = {}) {
    this.entries = [];
    this.uniqueKeys = new Set();
    this.nextId = 1;
    this.dataFile = typeof options.dataFile === 'string' && options.dataFile.trim()
      ? path.resolve(options.dataFile.trim())
      : '';

    const initialRecords = this._loadInitialRecords(seed);
    for (const item of initialRecords) {
      this._insert({ ...item });
    }

    if (this.dataFile && !fs.existsSync(this.dataFile)) {
      this._persist();
    }
  }

  _loadInitialRecords(seed) {
    if (!this.dataFile || !fs.existsSync(this.dataFile)) {
      return seed;
    }

    try {
      const raw = fs.readFileSync(this.dataFile, 'utf8');
      const parsed = JSON.parse(raw);
      return Array.isArray(parsed) && parsed.length > 0 ? parsed : seed;
    } catch (_err) {
      return seed;
    }
  }

  _persist() {
    if (!this.dataFile) return;

    try {
      fs.mkdirSync(path.dirname(this.dataFile), { recursive: true });
      const payload = JSON.stringify(
        this.entries.map((entry) => entry.dto),
        null,
        2
      );
      fs.writeFileSync(this.dataFile, payload, 'utf8');
    } catch (err) {
      console.error(`[city-explorer-backend] Failed to persist data to ${this.dataFile}:`, err.message);
    }
  }

  _insert(record) {
    const id = record.id || this.nextId;
    if (id >= this.nextId) {
      this.nextId = id + 1;
    }

    const dto = Object.freeze({
      id,
      name: record.name,
      country: record.country,
      continent: record.continent,
      population: record.population
    });

    this.entries.push({
      dto,
      searchToken: buildSearchToken(dto)
    });
    this.uniqueKeys.add(buildKey(dto.name, dto.country));
    return dto;
  }

  hasDuplicate(name, country) {
    return this.uniqueKeys.has(buildKey(name, country));
  }

  findAll({ query = '', limit, offset = 0 } = {}) {
    const normalizedQuery = normalize(query);
    let results;

    if (!normalizedQuery) {
      results = this.entries.map((entry) => entry.dto);
    } else {
      results = [];
      for (let i = 0; i < this.entries.length; i += 1) {
        const entry = this.entries[i];
        if (entry.searchToken.includes(normalizedQuery)) {
          results.push(entry.dto);
        }
      }
    }

    const total = results.length;
    const start = Math.max(0, Number(offset) || 0);
    const parsedLimit = Number(limit);
    const data = Number.isInteger(parsedLimit) && parsedLimit > 0
      ? results.slice(start, start + parsedLimit)
      : (start > 0 ? results.slice(start) : results);

    return { count: data.length, total, data };
  }

  create({ name, country, continent, population }) {
    const created = this._insert({ name, country, continent, population });
    this._persist();
    return created;
  }
}

function createCityRepository(seed, options) {
  return new CityRepository(seed, options);
}

module.exports = {
  CityRepository,
  createCityRepository,
  normalize
};
