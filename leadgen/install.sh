#!/bin/bash

# ============================================
# Jarvis LeadGen Skill - Instalador
# github.com/redangelboy/Jarvis-skills
# ============================================

echo "🤖 Instalando skill leadgen para Jarvis..."

SKILL_DIR="/root/.openclaw/skills/leadgen"
mkdir -p "$SKILL_DIR"
cd "$SKILL_DIR"

# --- index.js ---
cat > index.js << 'EOF'
const axios = require("axios");

const GOOGLE_API_KEY = process.env.GOOGLE_API_KEY || "AIzaSyCEVYtfJ1JP2LinCPvOnDfpvyjFBJc6Jt8";

const DEFAULT_CATEGORIES = [
  "restaurant", "hair_salon", "nail_salon", "auto_repair",
  "dentist", "plumber", "electrician", "gym", "bakery",
  "laundry", "barber", "florist", "photographer", "tattoo", "massage"
];

const DALLAS_LOCATION = "32.7767,-96.7970";
const RADIUS = 15000;

async function searchPlaces(category) {
  const url = "https://maps.googleapis.com/maps/api/place/nearbysearch/json";
  const params = { location: DALLAS_LOCATION, radius: RADIUS, type: category, key: GOOGLE_API_KEY };
  const response = await axios.get(url, { params });
  return response.data.results || [];
}

async function getPlaceDetails(placeId) {
  const url = "https://maps.googleapis.com/maps/api/place/details/json";
  const params = {
    place_id: placeId,
    fields: "name,formatted_address,formatted_phone_number,website,rating,user_ratings_total",
    key: GOOGLE_API_KEY
  };
  const response = await axios.get(url, { params });
  return response.data.result || null;
}

async function findLeads(category) {
  const places = await searchPlaces(category);
  const leads = [];
  for (const place of places) {
    if (!place.rating || place.rating < 3.5 || !place.user_ratings_total || place.user_ratings_total < 5) continue;
    const details = await getPlaceDetails(place.place_id);
    if (!details) continue;
    if (!details.website) {
      leads.push({
        name: details.name,
        address: details.formatted_address,
        phone: details.formatted_phone_number || "N/A",
        rating: details.rating,
        reviews: details.user_ratings_total,
        category,
        placeId: place.place_id
      });
    }
    await new Promise(r => setTimeout(r, 300));
  }
  return leads;
}

function formatLeadsMessage(leads, category) {
  if (leads.length === 0) return `📭 Sin leads para: *${category}*`;
  let msg = `🎯 *Leads sin website - ${category.toUpperCase()}*\n📍 Dallas, TX | ${leads.length} encontrados\n\n`;
  leads.forEach((lead, i) => {
    msg += `*${i + 1}. ${lead.name}*\n`;
    msg += `⭐ ${lead.rating} (${lead.reviews} reviews)\n`;
    msg += `📞 ${lead.phone}\n`;
    msg += `📍 ${lead.address}\n\n`;
  });
  msg += `💡 _Candidatos perfectos para venderles una web._`;
  return msg;
}

module.exports = {
  name: "leadgen",
  description: "Busca negocios en Dallas con buenas Google Reviews pero sin website",

  async onMessage(message, send) {
    const text = message.text?.toLowerCase() || "";
    const categoryMatch = text.match(/busca\s+(\w+)|leadgen\s+(\w+)/i);
    const requestedCategory = categoryMatch ? (categoryMatch[1] || categoryMatch[2]) : null;
    const categoriesToSearch = requestedCategory ? [requestedCategory] : DEFAULT_CATEGORIES;

    await send("🔍 Buscando leads en Dallas... un momento ⏳");
    let totalLeads = 0;

    for (const category of categoriesToSearch) {
      try {
        const leads = await findLeads(category);
        totalLeads += leads.length;
        if (leads.length > 0) await send(formatLeadsMessage(leads, category));
        await new Promise(r => setTimeout(r, 500));
      } catch (err) {
        await send(`⚠️ Error buscando ${category}: ${err.message}`);
      }
    }
    await send(`✅ Búsqueda completa. *${totalLeads} leads* encontrados sin website.`);
  },

  async runDaily(send) {
    await send("☀️ *Buenos días César!* Aquí tu reporte diario de leads:\n");
    const todayCategories = DEFAULT_CATEGORIES.slice(0, 5);
    let totalLeads = 0;
    for (const category of todayCategories) {
      try {
        const leads = await findLeads(category);
        totalLeads += leads.length;
        if (leads.length > 0) await send(formatLeadsMessage(leads, category));
        await new Promise(r => setTimeout(r, 500));
      } catch (err) {
        console.error(`Error en categoria ${category}:`, err.message);
      }
    }
    await send(`📊 *Resumen:* ${totalLeads} leads encontrados hoy. ¡A venderles una web! 💪`);
  }
};
EOF

# --- daily-leadgen.js ---
cat > daily-leadgen.js << 'EOF'
#!/usr/bin/env node
const leadgen = require("./index");
const axios = require("axios");

const BOT_TOKEN = process.env.TELEGRAM_BOT_TOKEN;
const CHAT_ID = process.env.TELEGRAM_CHAT_ID;

async function sendTelegram(text) {
  try {
    await axios.post(`https://api.telegram.org/bot${BOT_TOKEN}/sendMessage`, {
      chat_id: CHAT_ID,
      text,
      parse_mode: "Markdown"
    });
  } catch (err) {
    console.error("Error enviando Telegram:", err.message);
  }
}

leadgen.runDaily(sendTelegram).catch(console.error);
EOF

# --- package.json ---
cat > package.json << 'EOF'
{
  "name": "leadgen",
  "version": "1.0.0",
  "description": "Busca negocios en Dallas sin website con buenas Google Reviews",
  "main": "index.js",
  "dependencies": {
    "axios": "^1.6.0"
  }
}
EOF

# Instalar dependencias
echo "📦 Instalando dependencias..."
npm install

echo ""
echo "✅ Skill leadgen instalado correctamente!"
echo ""
echo "📌 Para el cron diario a las 8am, agrega esto con: crontab -e"
echo "0 8 * * * TELEGRAM_BOT_TOKEN=tu_token TELEGRAM_CHAT_ID=tu_chat_id node /root/.openclaw/skills/leadgen/daily-leadgen.js"
echo ""
echo "🤖 ¡Jarvis ya puede buscar leads!"
