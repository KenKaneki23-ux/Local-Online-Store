async function run() {
  const url = 'http://router.project-osrm.org/route/v1/driving/77.4126,23.2599;77.4126,23.2599?overview=full&geometries=polyline';
  try {
    const res = await fetch(url);
    const data = await res.json();
    console.log(data);
  } catch (err) {
    console.error(err);
  }
}
run();
