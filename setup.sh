#!/bin/bash

echo ""
echo "=============================================="
echo " MOUNTAINWALKER DIGITAL TWIN — FULL BUILD"
echo "=============================================="
echo ""

PROJECT="digital_twin"
BACKEND="$PROJECT/backend"
FRONTEND="$PROJECT/frontend"

echo ">>> Creating project folder: $PROJECT"
mkdir -p $PROJECT
cd $PROJECT

###############################
# BACKEND SETUP
###############################
echo ">>> Setting up backend..."
mkdir -p $BACKEND/{routes,services,utils}

echo ">>> Creating Python venv..."
python3 -m venv venv
source venv/bin/activate

echo ">>> Writing backend requirements.txt..."
cat <<EOF > $BACKEND/requirements.txt
Flask==3.0.2
numpy==1.26.4
EOF

echo ">>> Installing backend dependencies..."
pip install -r $BACKEND/requirements.txt >/dev/null

###############################
# BACKEND FILES
###############################

echo ">>> Creating backend files..."

# __init__.py
cat <<EOF > $BACKEND/__init__.py
# backend package
EOF

# app.py
cat <<EOF > $BACKEND/app.py
from flask import Flask
from routes import bp

def create_app():
    app = Flask(__name__)
    app.register_blueprint(bp)
    return app

if __name__ == "__main__":
    app = create_app()
    app.run(port=5001, debug=True)
EOF

# routes/__init__.py
cat <<EOF > $BACKEND/routes/__init__.py
from flask import Blueprint
bp = Blueprint("api", __name__)

from .vo2 import *
from .power import *
from .recovery import *
EOF

# VO2 route
cat <<EOF > $BACKEND/routes/vo2.py
from flask import request, jsonify
from . import bp
from services.vo2_engine import compute_vo2max

@bp.route("/api/vo2", methods=["POST"])
def vo2():
    data = request.json
    vo2 = compute_vo2max(
        watts=data.get("watts"),
        hr=data.get("heart_rate"),
        weight=data.get("weight_kg"),
        age=data.get("age")
    )
    return jsonify({"vo2max": vo2})
EOF

# Power route
cat <<EOF > $BACKEND/routes/power.py
from flask import request, jsonify
from . import bp
from services.power_engine import compute_power

@bp.route("/api/power", methods=["POST"])
def power():
    data = request.json
    return jsonify(compute_power(data.get("watts")))
EOF

# Recovery route
cat <<EOF > $BACKEND/routes/recovery.py
from flask import request, jsonify
from . import bp
from services.recovery_engine import recovery_score

@bp.route("/api/recovery", methods=["POST"])
def recovery():
    series = request.json.get("heart_rate_series", [])
    return jsonify({"recovery_score": recovery_score(series)})
EOF

###############################
# SERVICES
###############################
cat <<EOF > $BACKEND/services/vo2_engine.py
def compute_vo2max(watts, hr, weight, age):
    if not watts or not hr or not weight:
        return 0
    base = (watts / weight) * 10
    hr_factor = 130 / hr
    age_factor = max(0.6, 1 - (age - 30) * 0.005)
    return round(base * hr_factor * age_factor * 15, 2)
EOF

cat <<EOF > $BACKEND/services/power_engine.py
def compute_power(watts):
    return {
        "watts": watts,
        "horsepower": round(watts / 745.7, 4),
        "kcal_per_hour": round(watts * 0.86, 2)
    }
EOF

cat <<EOF > $BACKEND/services/recovery_engine.py
def recovery_score(series):
    if len(series) < 2:
        return 0
    drop = series[0] - series[-1]
    return round(drop / 40, 2)
EOF


###############################
# FRONTEND SETUP
###############################
echo ">>> Setting up frontend..."
mkdir -p $FRONTEND
cd $FRONTEND

echo ">>> Creating Vite React app (non-interactive)..."
npm create vite@latest . --template react --force >/dev/null 2>&1

echo ">>> Installing axios..."
npm install axios >/dev/null

echo ">>> Replacing App.jsx..."
cat <<EOF > $FRONTEND/src/App.jsx
import { useState } from 'react'
import axios from 'axios'

export default function App() {
  const [watts, setWatts] = useState("")
  const [vo2, setVo2] = useState(null)

  const computeVO2 = async () => {
    const res = await axios.post("http://localhost:5001/api/vo2", {
      watts: Number(watts),
      heart_rate: 150,
      weight_kg: 82,
      age: 45
    })
    setVo2(res.data.vo2max)
  }

  return (
    <div style={{ padding: "2rem" }}>
      <h1>Digital Twin</h1>
      <input
        placeholder="Watts"
        value={watts}
        onChange={e => setWatts(e.target.value)}
      />
      <button onClick={computeVO2}>Compute VO₂</button>

      {vo2 && <h2>VO₂max: {vo2}</h2>}
    </div>
  )
}
EOF

###############################
# RUN SCRIPT
###############################
cd ..
echo ">>> Creating run_dev.sh..."

cat <<EOF > run_dev.sh
#!/bin/bash

echo "Starting backend..."
cd backend
source ../venv/bin/activate
python3 app.py &
BACK_PID=$!

echo "Starting frontend..."
cd ../frontend
npm run dev &
FRONT_PID=$!

wait \$BACK_PID \$FRONT_PID
EOF

chmod +x run_dev.sh

echo ""
echo "=============================================="
echo "   DONE! 🎉  Run the app using:"
echo "   ./run_dev.sh"
echo "=============================================="
echo ""
