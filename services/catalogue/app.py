
from flask import Flask, jsonify

app = Flask(__name__)

catalogue = [
    {
        "id": 1,
        "title": "Inception",
        "genre": "Sci-Fi",
        "year": 2010
    },
    {
        "id": 2,
        "title": "Interstellar",
        "genre": "Sci-Fi",
        "year": 2014
    },
    {
        "id": 3,
        "title": "The Dark Knight",
        "genre": "Action",
        "year": 2008
    }
]


@app.route("/")
def home():
    return jsonify({
        "service": "Media Catalogue Service",
        "message": "Service is running"
    })


@app.route("/health")
def health():
    return jsonify({
        "status": "healthy",
        "service": "catalogue"
    }), 200


@app.route("/api/catalogue", methods=["GET"])
def get_catalogue():
    return jsonify(catalogue), 200


@app.route("/api/catalogue/<int:media_id>", methods=["GET"])
def get_media(media_id):
    for media in catalogue:
        if media["id"] == media_id:
            return jsonify(media), 200

    return jsonify({"error": "Media not found"}), 404


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
