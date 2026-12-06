/** Render the WGSL port to a WebGPU canvas, using extended range when supported. */
export async function createWebGPU(canvas, onLoss) {
  const adapter = await navigator.gpu?.requestAdapter();
  if (!adapter) throw new Error('WebGPU unavailable');
  const device = await adapter.requestDevice();
  try {
    const response = await fetch(new URL('./nebula.wgsl?v=voyage-1', import.meta.url));
    if (!response.ok) throw new Error('Missing WGSL shader');
    const module = device.createShaderModule({ code: await response.text() });
    const messages = (await module.getCompilationInfo()).messages;
    if (messages.some(message => message.type === 'error')) {
      throw new Error(messages.map(message => message.message).join('\n'));
    }
    const context = canvas.getContext('webgpu');
    if (!context) throw new Error('WebGPU canvas unavailable');
    const parameter = new URLSearchParams(location.search).get('hdr');
    let hdr = parameter === '1' || (parameter !== '0' && matchMedia('(dynamic-range: high)').matches);
    let format;
    let pipeline;

    async function configure() {
      format = hdr ? 'rgba16float' : navigator.gpu.getPreferredCanvasFormat();
      pipeline = await device.createRenderPipelineAsync({
        layout: 'auto',
        vertex: { module, entryPoint: 'vertex' },
        fragment: { module, entryPoint: 'fragment', targets: [{ format }] },
      });
      device.pushErrorScope('validation');
      try {
        context.configure({ device, format, toneMapping: { mode: hdr ? 'extended' : 'standard' } });
      } finally {
        const error = await device.popErrorScope();
        if (error) throw new Error(error.message);
      }
    }
    try {
      await configure();
    } catch (error) {
      if (!hdr) throw error;
      hdr = false;
      await configure();
    }

    const values = new Float32Array(20);
    const uniforms = device.createBuffer({ size: values.byteLength, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST });
    const bindGroup = device.createBindGroup({
      layout: pipeline.getBindGroupLayout(0),
      entries: [{ binding: 0, resource: { buffer: uniforms } }],
    });
    canvas.dataset.renderer = hdr ? 'webgpu-hdr' : 'webgpu-sdr';
    device.lost.then(onLoss);
    return (time, x, y, impact, warp, scale, motion, view) => {
      values[0] = canvas.width;
      values[1] = canvas.height;
      values[2] = time;
      values[3] = Number(hdr);
      values[4] = x;
      values[5] = y;
      values[6] = impact[0];
      values[7] = impact[1];
      values[8] = impact[2];
      values[9] = warp;
      values[10] = scale;
      values[11] = Number(motion);
      values[12] = view ? view.sector.x + (view.progress - 0.45) * 0.18 - x * 0.045 : 0;
      values[13] = view ? view.sector.y - y * 0.045 : 0;
      values[14] = view ? view.sector.size * view.passage : 0;
      values[15] = view ? Math.min(1, view.progress * 28, (1 - view.progress) * 12) : 0;
      values[16] = view?.sector.type ?? 0;
      values[17] = view?.sector.shade ?? 0;
      values[18] = view?.sector.tilt ?? 0;
      values[19] = view?.progress ?? 0;
      device.queue.writeBuffer(uniforms, 0, values);
      const encoder = device.createCommandEncoder();
      const pass = encoder.beginRenderPass({
        colorAttachments: [{ view: context.getCurrentTexture().createView(), loadOp: 'clear', storeOp: 'store' }],
      });
      pass.setPipeline(pipeline);
      pass.setBindGroup(0, bindGroup);
      pass.draw(3);
      pass.end();
      device.queue.submit([encoder.finish()]);
    };
  } catch (error) {
    device.destroy();
    throw error;
  }
}
