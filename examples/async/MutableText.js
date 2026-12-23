export async function app(id, fetchNumber, observe = () => {}) {
    const childName = async key => {
        await fetchNumber(key);
        return key > 0 ? '新しい値' : '古い値';
    };
    let title = '最初の値';
    title = await childName(id);
    const snapshot = title;
    title = await childName(id + 1);
    observe(snapshot);
    observe(title);
    return title;
}
