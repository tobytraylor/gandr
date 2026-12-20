export function createQuantumParticles(THREE) {
  const geometry = new THREE.PlaneGeometry(0.72, 0.72);
  const seeds = new Float32Array(2048);
  for (let i = 0; i < seeds.length; i++) seeds[i] = i * 1.61803398875;
  geometry.setAttribute(
    "quantumSeed",
    new THREE.InstancedBufferAttribute(seeds, 1),
  );
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    uniforms: {
      sceneTime: { value: 0 },
      haze: { value: 0.7 },
      particleOpacity: { value: 0.65 },
      jitter: { value: 0.45 },
    },
    vertexShader: `
      attribute float quantumSeed;
      varying vec2 cloudUV;
      varying vec3 tint;
      varying float cloudSeed;
      uniform float sceneTime, jitter;
      float hash(float n) { return fract(sin(n*127.1)*43758.5453); }
      void main() {
        cloudUV = uv*2.0-1.0;
        cloudSeed = quantumSeed;
        tint = instanceColor;
        vec4 localCenter = instanceMatrix*vec4(0.0,0.0,0.0,1.0);
        float beat = floor(sceneTime*12.0+quantumSeed);
        localCenter.xyz += (vec3(hash(beat+quantumSeed),hash(beat+quantumSeed+19.0),hash(beat+quantumSeed+53.0))-0.5)*jitter*0.18;
        vec4 center = modelViewMatrix*localCenter;
        float size = length(instanceMatrix[0].xyz);
        center.xy += position.xy*size;
        gl_Position = projectionMatrix*center;
      }
    `,
    fragmentShader: `
      varying vec2 cloudUV;
      varying vec3 tint;
      varying float cloudSeed;
      uniform float sceneTime, haze, particleOpacity;
      float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
      float noise(vec2 p) {
        vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
        return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
      }
      void main() {
        vec2 p=cloudUV;
        float t=sceneTime*0.45;
        vec2 drift=vec2(sin(t+cloudSeed),cos(t*1.3+cloudSeed*1.7));
        p += drift*haze*0.12;
        float n=noise(p*4.0+drift+cloudSeed);
        float radius=dot(p,p);
        float cloud=exp(-radius*mix(8.0,3.6,haze));
        cloud *= 1.0-smoothstep(0.45,1.0,radius);
        cloud *= mix(1.0,0.4+n*0.8,haze);
        float flicker=0.68+0.32*sin(floor(sceneTime*12.0+cloudSeed)*2.1+cloudSeed);
        float alpha=cloud*particleOpacity*flicker*0.62;
        if(alpha<0.003) discard;
        gl_FragColor=vec4(tint*(0.55+cloud*0.45),alpha);
      }
    `,
  });
  return { geometry, material };
}
