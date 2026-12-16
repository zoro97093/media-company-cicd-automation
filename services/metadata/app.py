
from flask import Flask, jsonify

app = Flask(__name__)

metadata = [
    {
        "media_id": 1,
        "language": "English",
        "duration": 148,
        "rating": 8.8
    },
    {
        "media_id": 2,
        "language": "English",
        "duration": 169,
        "rating": 8.7
    },
    {
        "media_id": 3,
        "language": "English",
        "duration": 152,
        "rating": 9.0
    }
]


@app.route("/")
def home():
    return jsonify({
        "service": "Media Metadata Service",
        "message": "Service is running"
    })


@app.route("/health")
def health():
    return jsonify({
        "status": "healthy",
        "service": "metadata"
    }), 200


@app.route("/api/metadata", methods=["GET"])
def get_metadata():
    return jsonify(metadata), 200


@app.route("/api/metadata/<int:media_id>", methods=["GET"])
def get_media_metadata(media_id):
    for item in metadata:
        if item["media_id"] == media_id:
            return jsonify(item), 200

    return jsonify({"error": "Metadata not found"}), 404


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001, debug=False)
